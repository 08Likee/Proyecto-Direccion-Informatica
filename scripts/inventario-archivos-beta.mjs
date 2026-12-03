// Offline, read-only reconciliation. Never removes, moves, overwrites or exports file contents.
import { lstat, readdir } from 'node:fs/promises';
import { homedir } from 'node:os';
import { join,resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { createRequire } from 'node:module';
import { existsSync } from 'node:fs';
import { loadEnvFile } from 'node:process';
import { PrivateFiles } from '../backend/src/infrastructure/storage/private-files.ts';
import { photoMetadata } from '../backend/src/packages/pk01-usuarios-seguridad/business/photo.model.ts';
const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/;
const ref=v=>typeof v==='string'&&v.startsWith('beta-privado:')&&uuid.test(v.slice(13));
const valid=m=>m&&ref(m.referencia)&&typeof m.hash==='string'&&/^[0-9a-f]{64}$/.test(m.hash)&&Number.isSafeInteger(m.tamano)&&m.tamano>0&&m.tamano<=50_000_000;
export function localDatabase(value){
 const u=new URL(value);
 if(!['postgres:','postgresql:'].includes(u.protocol)||!['127.0.0.1','localhost','[::1]'].includes(u.hostname)||decodeURIComponent(u.username)!=='di_beta_seguridad'||u.pathname!=='/direccion_informatica_pruebas'||u.search||u.hash)throw Error('Conexión local beta no válida');
 return u.toString();
}
export async function inspectInventory(root,documents,photos){
 const report={referencias:0,verificadas:0,faltantes:0,inconsistentes:0,metadatosInvalidos:0,externas:0,sinReferencia:0,entradasNoReconocidas:0,incidencias:[]};
 const issue=(tipo,origen,id)=>{report[tipo]++;if(report.incidencias.length<100)report.incidencias.push({tipo,origen,id});};
 const references=new Set();const entries=[];
 for(const d of documents){const m={referencia:d.referencia,hash:d.hash,tamano:Number(d.tamano)};if(!ref(m.referencia)){if(typeof m.referencia==='string'&&m.referencia.startsWith('beta-privado:'))issue('metadatosInvalidos','documento',d.id);else report.externas++;continue;}references.add(m.referencia.slice(13));entries.push({m,origen:'documento',id:d.id});}
 for(const p of photos){const m=photoMetadata(p.referencia);if(!m){issue('metadatosInvalidos','fotografia',p.id);continue;}references.add(m.referencia.slice(13));entries.push({m,origen:'fotografia',id:p.id});}
 report.referencias=entries.length;
 let names=[];let exists=true;
 try{const stat=await lstat(root);if(!stat.isDirectory()||stat.isSymbolicLink()||(process.platform!=='win32'&&(stat.mode&0o077)!==0))throw Error('Directorio privado inseguro');names=await readdir(root);}catch(e){if(e?.code!=='ENOENT')throw e;exists=false;}
 const storage=new PrivateFiles(root);
 for(const {m,origen,id} of entries){if(!valid(m)){issue('metadatosInvalidos',origen,id);continue;}if(!exists){issue('faltantes',origen,id);continue;}try{await lstat(join(root,m.referencia.slice(13)));}catch(e){if(e?.code==='ENOENT'){issue('faltantes',origen,id);continue;}throw e;}try{await storage.read(m);report.verificadas++;}catch{issue('inconsistentes',origen,id);}}
 for(const name of names){const stat=await lstat(join(root,name));if(!uuid.test(name)||!stat.isFile()||stat.isSymbolicLink()||stat.nlink!==1){report.entradasNoReconocidas++;continue;}if(!references.has(name))report.sinReferencia++;}
 // Unknown metadata can prevent exact attribution; never classify candidates as safe to delete.
 return {...report,inventarioCompleto:report.metadatosInvalidos===0&&report.externas===0&&report.entradasNoReconocidas===0,soloLectura:true};
}
export function inventoryHasIssues(report){return !!(report.faltantes||report.inconsistentes||report.metadatosInvalidos||report.sinReferencia||report.entradasNoReconocidas||report.externas);}
export async function inventoryForClient(client,root){
 await client.query('BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY');
 try{
  if(!(await client.query('SELECT pg_try_advisory_xact_lock(20261126,101) adquirido')).rows[0].adquirido)throw Error('Operación concurrente');
  const documents=(await client.query("SELECT id_archivo::text id,referencia_almacenamiento referencia,hash_contenido hash,tamano_bytes::text tamano FROM administrativo.archivo_documental WHERE tipo_soporte='DIGITAL' ORDER BY id_archivo")).rows;
  const photos=(await client.query('SELECT id_cuenta::text id,referencia_fotografia referencia FROM seguridad.cuenta_personal WHERE referencia_fotografia IS NOT NULL ORDER BY id_cuenta')).rows;
  const report=await inspectInventory(root,documents,photos);await client.query('COMMIT');return report;
 }catch(e){await client.query('ROLLBACK').catch(()=>{});throw e;}
}
async function main(){
 if(process.argv.length!==3||process.argv[2]!=='--backend-detenido'){console.error('Detenga backend y trabajadores, y ejecute npm run beta:inventario -- --backend-detenido (5432). Para 5433 use npm run beta:inventory.');process.exitCode=2;return;}
 const rootProject=fileURLToPath(new URL('../',import.meta.url));const env=resolve(rootProject,'.env');if(existsSync(env))loadEnvFile(env);
 const connectionString=localDatabase(process.env.SECURITY_DATABASE_URL??'');
 const port=new URL(connectionString).port||'5432';
 if(port!=='5432'||(process.env.LOCALAPPDATA&&resolve(homedir()).toLowerCase()===resolve(process.env.LOCALAPPDATA,'DI_Beta1_Aceptacion_Archivos').toLowerCase()))throw Error('Para aceptacion 5433 use beta:inventory');
 const require=createRequire(new URL('../backend/package.json',import.meta.url));const {Client}=require('pg');
 const client=new Client({connectionString,connectionTimeoutMillis:3000,statement_timeout:15000,application_name:'di-beta-inventario'});
 try{await client.connect();
 const identity=(await client.query('SELECT current_database() db, session_user usuario, inet_server_port() puerto')).rows[0];if(identity.db!=='direccion_informatica_pruebas'||identity.usuario!=='di_beta_seguridad'||identity.puerto!==5432)throw Error('Base, puerto o usuario no autorizado');
 const report=await inventoryForClient(client,join(homedir(),'.di-beta-archivos'));console.log(JSON.stringify(report,null,2));if(inventoryHasIssues(report))process.exitCode=1;
 }finally{await client.end();}
}
if(process.argv[1]&&resolve(process.argv[1])===fileURLToPath(import.meta.url))main().catch(()=>{console.error('Inventario no completado. Revise conexión local, permisos y ausencia de operaciones concurrentes. No se modificaron datos.');process.exitCode=2;});
