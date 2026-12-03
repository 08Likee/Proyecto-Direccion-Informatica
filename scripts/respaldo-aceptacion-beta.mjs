// Offline acceptance backup, explicit destination and confirmation; no purge or restore.
import { createHash, randomUUID } from 'node:crypto';
import { createReadStream } from 'node:fs';
import { lstat, realpath, readdir, mkdir, copyFile, writeFile, readFile, rename } from 'node:fs/promises';
import { constants } from 'node:fs';
import { join, resolve, parse, isAbsolute } from 'node:path';
import { spawn } from 'node:child_process';
import { createRequire } from 'node:module';
import { inventoryForClient, inventoryHasIssues } from './inventario-archivos-beta.mjs';
const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/;
const roleNames=['di_pruebas_propietario','di_pruebas_migraciones','di_pruebas_aplicacion','di_beta_portal','di_beta_seguridad','di_beta_recuperacion'];
export function independentVolume(destination,profile,project,cluster,parsePath=parse){
 const roots=[destination,profile,project,cluster].map(p=>parsePath(p).root.toLowerCase());
 return /^[a-z]:\\$/.test(roots[0])&&roots.slice(1).every(r=>r&&r!==roots[0]);
}
async function safeDir(path){const st=await lstat(path);if(!st.isDirectory()||st.isSymbolicLink())throw Error('Directorio no valido');const real=await realpath(path);if(resolve(real).toLowerCase()!==resolve(path).toLowerCase())throw Error('Ruta redirigida');}
async function fileInfo(path){const st=await lstat(path);if(!st.isFile()||st.isSymbolicLink()||st.nlink!==1)throw Error('Archivo no regular');const hash=createHash('sha256');for await(const chunk of createReadStream(path))hash.update(chunk);const after=await lstat(path);if(st.size!==after.size||st.mtimeMs!==after.mtimeMs||st.ino!==after.ino)throw Error('Archivo modificado durante lectura');return {bytes:st.size,sha256:hash.digest('hex')};}
export async function copyOriginals(source,dest){
 await safeDir(source);await mkdir(dest,{mode:0o700});const files=[];
 for(const name of (await readdir(source)).sort()){
  if(!uuid.test(name))throw Error('Entrada de almacenamiento no reconocida');
  const original=join(source,name),target=join(dest,name),before=await fileInfo(original);
  await copyFile(original,target,constants.COPYFILE_EXCL);const copied=await fileInfo(target),after=await fileInfo(original);
  if(JSON.stringify(before)!==JSON.stringify(copied)||JSON.stringify(before)!==JSON.stringify(after))throw Error('Copia documental inconsistente');
  files.push({ruta:'.di-beta-archivos/'+name,...copied});
 }
 return files;
}
function validEntry(e){return e&&typeof e.ruta==='string'&&(e.ruta==='base.backup'||e.ruta==='configuracion.json'||(e.ruta.startsWith('.di-beta-archivos/')&&uuid.test(e.ruta.slice(18))))&&Number.isSafeInteger(e.bytes)&&e.bytes>0&&/^[a-f0-9]{64}$/.test(e.sha256);}
// '.di-beta-archivos/' has 18 characters. Manifest never provides arbitrary filesystem paths.
export async function verifyBackup(folder){
 await safeDir(folder);const manifestPath=join(folder,'manifest.json');const st=await lstat(manifestPath);if(!st.isFile()||st.isSymbolicLink()||st.nlink!==1||st.size>16_000_000)throw Error('Manifest invalido');
 const m=JSON.parse(await readFile(manifestPath,'utf8'));if(m.formato!==1||m.base!=='direccion_informatica_pruebas'||m.puerto!==5433||!Array.isArray(m.archivos)||m.archivos.length<2||!m.archivos.every(validEntry))throw Error('Manifest invalido');
 const names=new Set(m.archivos.map(e=>e.ruta));if(names.size!==m.archivos.length||!names.has('base.backup')||!names.has('configuracion.json'))throw Error('Manifest incompleto');
 const store=join(folder,'.di-beta-archivos');await safeDir(store);const expected=['base.backup','configuracion.json','manifest.json','.di-beta-archivos'].sort();
 if(JSON.stringify((await readdir(folder)).sort())!==JSON.stringify(expected))throw Error('Entradas de respaldo no reconocidas');
 const actual=(await readdir(store)).map(n=>'.di-beta-archivos/'+n);if(actual.length!==names.size-2||!actual.every(n=>names.has(n)))throw Error('Inventario de respaldo no coincide');
 for(const e of m.archivos){const info=await fileInfo(join(folder,...e.ruta.split('/')));if(info.bytes!==e.bytes||info.sha256!==e.sha256)throw Error('Hash o tamano inconsistente');}
 return {archivos:m.archivos.length,originales:actual.length,bytes:m.archivos.reduce((n,e)=>n+e.bytes,0),fechaUtc:m.fechaUtc,integridad:true,restauracionVerificada:false};
}
function native(executable,args,password){return new Promise((res,rej)=>{
 // Remove libpq environment overrides, no shell, no password argument, no raw diagnostics.
 const env=Object.fromEntries(Object.entries(process.env).filter(([k])=>!/^PG/i.test(k)&&!/^BETA_BACKUP_PASSWORD$/i.test(k)&&!/(DATABASE_URL|SECURITY_DATABASE_URL|BETA_FLOW_DIRECTOR_PASSWORD)$/i.test(k)));
 if(password)env.PGPASSWORD=password;
 const child=spawn(executable,args,{env,windowsHide:true,stdio:'ignore',shell:false});
 child.once('error',()=>rej(Error('No se pudo ejecutar herramienta PostgreSQL')));child.once('exit',code=>code===0?res():rej(Error('Herramienta PostgreSQL no completada')));
 });}
export async function createBackup({security,portal,profile,root,summary,periods,env}){
 if(process.platform!=='win32'||env.BETA_BACKUP_CONFIRM!=='RESPALDAR-5433'||!env.BETA_BACKUP_PASSWORD||env.BETA_BACKUP_PGBIN!=='C:\\Program Files\\PostgreSQL\\16\\bin'||!env.BETA_BACKUP_DEST||!isAbsolute(env.BETA_BACKUP_DEST))throw Error('Respaldo no autorizado');
 const destination=resolve(env.BETA_BACKUP_DEST),cluster=join(env.LOCALAPPDATA,'DI_Beta1_Aceptacion_PG16');
 if(!independentVolume(destination,profile,root,cluster))throw Error('Volumen independiente requerido');await safeDir(destination);
 const password=env.BETA_BACKUP_PASSWORD;delete env.BETA_BACKUP_PASSWORD;delete env.BETA_BACKUP_CONFIRM;
 const {Client}=createRequire(new URL('../backend/package.json',import.meta.url))('pg');
 const admin=new Client({host:'127.0.0.1',port:5433,database:'direccion_informatica_pruebas',user:'postgres',password,connectionTimeoutMillis:5000,statement_timeout:15000,application_name:'di-beta30-backup-admin'});
 let locked=false,stage='identidad',partial;const started=new Date();
 try{
  await admin.connect();const {rows:[identity]}=await admin.query("SELECT current_database()='direccion_informatica_pruebas' AND inet_server_port()=5433 AND inet_server_addr()='127.0.0.1'::inet AND session_user='postgres' AND current_user='postgres' AND current_setting('data_directory')=$1 AS correcto",[join(cluster,'data').replaceAll('\\','/')]);
  // PostgreSQL on Windows normally returns forward-slash paths; compare case and separators without trusting an arbitrary server.
  if(identity?.correcto!==true){const {rows:[r]}=await admin.query("SELECT current_database() db,inet_server_port() puerto,host(inet_server_addr()) direccion,session_user usuario,current_user actual,current_setting('data_directory') ruta");if(r?.db!=='direccion_informatica_pruebas'||r.puerto!==5433||r.direccion!=='127.0.0.1'||r.usuario!=='postgres'||r.actual!=='postgres'||resolve(r.ruta).toLowerCase()!==resolve(cluster,'data').toLowerCase())throw Error('Identidad de respaldo incorrecta');}
  const ownPids=[(await security.query('SELECT pg_backend_pid() pid')).rows[0].pid,(await portal.query('SELECT pg_backend_pid() pid')).rows[0].pid];
  const quiet=async()=>{const {rows:[r]}=await admin.query("SELECT count(*)::int n FROM pg_stat_activity WHERE datname=current_database() AND backend_type='client backend' AND pid<>pg_backend_pid() AND NOT(pid=ANY($1::int[]))",[ownPids]);if(r.n!==0)throw Error('Existen conexiones externas; cierre otros clientes');};
  stage='exclusion';await quiet();locked=(await security.query('SELECT pg_try_advisory_lock(20261126,101) adquirido')).rows[0].adquirido;if(!locked)throw Error('Operacion concurrente');
  stage='inventario_previo';const source=join(profile,'.di-beta-archivos'),inventory=await inventoryForClient(security,source);if(inventoryHasIssues(inventory)||!inventory.inventarioCompleto)throw Error('Inventario con incidencias');
  const name=`Beta1-${started.toISOString().replace(/[:.]/g,'-')}-${randomUUID()}`;partial=join(destination,name+'.partial');await mkdir(partial,{mode:0o700});
  stage='dump';await quiet();await native(join(env.BETA_BACKUP_PGBIN,'pg_dump.exe'),['-h','127.0.0.1','-p','5433','-U','postgres','-d','direccion_informatica_pruebas','-w','-Fc','-f',join(partial,'base.backup')],password);
  await native(join(env.BETA_BACKUP_PGBIN,'pg_restore.exe'),['--list',join(partial,'base.backup')]);
  stage='originales';const originals=await copyOriginals(source,join(partial,'.di-beta-archivos'));const copyInventory=await inventoryForClient(security,join(partial,'.di-beta-archivos'));
  if(inventoryHasIssues(copyInventory)||!copyInventory.inventarioCompleto||JSON.stringify(inventory)!==JSON.stringify(copyInventory))throw Error('Inventario de copia inconsistente');
  stage='configuracion';const roles=(await admin.query('SELECT rolname,rolcanlogin,rolinherit,rolsuper,rolcreatedb,rolcreaterole,rolreplication,rolbypassrls FROM pg_roles WHERE rolname=ANY($1::text[]) ORDER BY rolname',[roleNames])).rows;
  if(roles.length!==roleNames.length)throw Error('Roles necesarios no encontrados');
  const memberships=(await admin.query('SELECT r.rolname rol,m.rolname miembro,a.admin_option,a.inherit_option,a.set_option FROM pg_auth_members a JOIN pg_roles r ON r.oid=a.roleid JOIN pg_roles m ON m.oid=a.member WHERE r.rolname=ANY($1::text[]) OR m.rolname=ANY($1::text[]) ORDER BY 1,2',[roleNames])).rows;
  const config={formato:1,postgresVersion:(await admin.query('SHOW server_version')).rows[0].server_version,base:'direccion_informatica_pruebas',host:'127.0.0.1',puerto:5433,roles,memberships,almacenamiento:'.di-beta-archivos',canales:{capturaLocal:true,correo:false,push:false,registroUniversitarioPublico:false},conteosB24:summary,periodosB24:periods,referencias:inventory.referencias,secretos:'No incluidos. Recrear credenciales tecnicas y configurar canales antes de uso; no restaurar buzones ni sesiones activas.'};
  await writeFile(join(partial,'configuracion.json'),JSON.stringify(config,null,2),{flag:'wx',mode:0o600});
  stage='verificacion';await quiet();const files=[{ruta:'base.backup',...await fileInfo(join(partial,'base.backup'))},{ruta:'configuracion.json',...await fileInfo(join(partial,'configuracion.json'))},...originals];
  await writeFile(join(partial,'manifest.json'),JSON.stringify({formato:1,base:'direccion_informatica_pruebas',puerto:5433,fechaUtc:started.toISOString(),archivos:files},null,2),{flag:'wx',mode:0o600});
  const result=await verifyBackup(partial);await rename(partial,join(destination,name));partial=undefined;console.log(JSON.stringify(result,null,2));console.log(`RESPALDO B30 OK: ${name}. No se realizo restauracion.`);
 }catch{console.error(`Respaldo B30 interrumpido en ${stage}. ${partial?'Se conserva carpeta .partial; no es un respaldo aprobado.':''}`);throw Error('Respaldo no completado');}
 finally{if(locked)await security.query('SELECT pg_advisory_unlock(20261126,101)').catch(()=>{});await admin.end().catch(()=>{});}
}
