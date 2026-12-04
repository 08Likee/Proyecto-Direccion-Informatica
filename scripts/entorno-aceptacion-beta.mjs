import { runStabilization } from './estabilizacion-aceptacion-beta.mjs';
import { runAnalysis } from './analisis-aceptacion-beta.mjs';
import { runAssistantIsolation } from './asistente-aislamiento-r06.mjs';
import { runAssistant } from './asistente-aceptacion-beta.mjs';
import { runImport } from './importacion-aceptacion-beta.mjs';
import { runSearch } from './busqueda-aceptacion-beta.mjs';
// Guarded acceptance entry point. No .env fallback, data reload or migrations.
import { createRequire } from 'node:module';
import { homedir } from 'node:os';
import { join, resolve } from 'node:path';
import { lstat, readFile, writeFile } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';
import { acceptanceUrl, acceptanceHome } from './datos-aceptacion-beta.mjs';
import { randomUUID } from 'node:crypto';
import { runQuality } from './calidad-aceptacion-beta.mjs';
import { createBackup } from './respaldo-aceptacion-beta.mjs';
import { runFlows } from './flujos-aceptacion-beta.mjs';
import { runAcademicRecords } from './antecedentes-aceptacion-beta.mjs';
import { runEvents } from './eventos-aceptacion-beta.mjs';
import { runPoa } from './poa-aceptacion-beta.mjs';
import { runFaculty } from './docentes-aceptacion-beta.mjs';
import { runProfiles } from './perfiles-aceptacion-beta.mjs';
import { inventoryForClient, inventoryHasIssues } from './inventario-archivos-beta.mjs';
const require=createRequire(new URL('../backend/package.json',import.meta.url));
const root=fileURLToPath(new URL('../',import.meta.url));
const roles={DATABASE_URL:'di_beta_portal',SECURITY_DATABASE_URL:'di_beta_seguridad'};
const externalOff={DI_BETA_MAIL_CAPTURE:'1',DI_BETA_NOTICE_MAIL:'0',DI_BETA_SECURITY_MAIL:'0',DI_BETA_PUSH:'0',BETA_PUBLICAR_REGISTRO_UNIVERSITARIO:'0'};
export function acceptanceConfig(env,home){
 const profile=acceptanceHome(home,env.LOCALAPPDATA);
 const urls=Object.fromEntries(Object.entries(roles).map(([key,role])=>[key,acceptanceUrl(env[key],role)]));
 return {profile,env:{...urls,...externalOff}};
}
export async function verifyIdentity(client,role){
 const {rows:[r]}=await client.query(`SELECT current_database()='direccion_informatica_pruebas' AND inet_server_port()=5433 AND inet_server_addr()='127.0.0.1'::inet AND session_user=$1 AND current_user=$1 AS correcto, NOT (rolsuper OR rolcreatedb OR rolcreaterole OR rolreplication OR rolbypassrls) AND rolcanlogin AS limitado FROM pg_roles WHERE rolname=session_user`,[role]);
 if(r?.correcto!==true||r.limitado!==true)throw Error('Identidad o privilegios de PostgreSQL incorrectos');
}
export function parseCredentials(content){
 const lines=content.replace(/^\uFEFF/,'').split(/\r?\n/).filter(x=>x.trim());
 const entries=lines.map(line=>{const parts=line.split('|').map(s=>s.trim());if(parts.length!==3||!/^b24-personal-[1-6]@example\.invalid$/.test(parts[0])||!parts[1]||!parts[2])throw Error('Formato de credenciales B24 no valido');return {correo:parts[0],contrasena:parts[1]};});
 if(entries.length!==6||new Set(entries.map(e=>e.correo)).size!==6)throw Error('Se requieren seis credenciales B24 distintas');
 return entries.sort((a,b)=>a.correo.localeCompare(b.correo));
}
export function fixturePeriods(rows){
 return Array.isArray(rows)&&rows.length===6&&new Set(rows.map(x=>x.id)).size===6&&rows.every((r,i)=>typeof r.id==='string'&&/^[1-9]\d*$/.test(r.id)&&r.nombre===`B24 FICTICIO 0${i+1}`);
}
export function catalogIncludes(catalog,periods){return Array.isArray(catalog)&&periods.every(p=>catalog.some(x=>x.id===p.id&&x.nombre===p.nombre));}
async function readSummary(security,portal){
 const periods=(await security.query("SELECT id_periodo_academico::text id,gestion,identificacion_periodo nombre,tipo_periodo tipo FROM academico.periodo_academico WHERE identificacion_periodo LIKE 'B24 FICTICIO %' ORDER BY identificacion_periodo")).rows;
 const summary=(await security.query(`SELECT
 (SELECT count(*)::int FROM seguridad.rol WHERE nombre LIKE 'B24 %') roles,
 (SELECT count(*)::int FROM seguridad.cuenta_personal WHERE identificador_personal LIKE 'B24-%') cuentas,
 (SELECT count(*)::int FROM seguridad.cuenta_personal WHERE identificador_personal LIKE 'B24-%' AND estado_cuenta='ACTIVA') activas,
 (SELECT count(*)::int FROM administrativo.correspondencia WHERE numero_referencia LIKE 'B24-%') correspondencias,
 (SELECT count(*)::int FROM administrativo.solicitud_estudiantil WHERE registro_universitario LIKE 'B24-%') solicitudes,
 (SELECT count(*)::int FROM transversal.version_publicacion WHERE titulo LIKE 'B24 PRUEBA%') publicaciones,
 (SELECT count(*)::int FROM administrativo.archivo_documental WHERE nombre_original LIKE 'B24-%.pdf' AND tipo_soporte='DIGITAL') pdf,
 (SELECT count(*)::int FROM administrativo.archivo_documental WHERE nombre_original LIKE 'B24-%.png' AND tipo_soporte='DIGITAL') png`)).rows[0];
 const publicRows=(await portal.query("SELECT id_version_publicacion::text id,titulo FROM transversal.vw_publicacion_vigente WHERE titulo LIKE 'B24 PRUEBA%' ORDER BY id_version_publicacion")).rows;
 console.log('Datos B24 actuales (pueden cambiar durante la aceptacion):');console.table([ {...summary,periodos:periods.length,publicacionesVigentes:publicRows.length} ]);console.table(periods);
 return {periods,summary,publicRows};
}
export async function checkThemeMigration(client){
 const {rows:[r]}=await client.query(`SELECT convalidated AND obj_description(oid,'pg_constraint')='DI_BETA26_TEMAS_V1' AND position('AZUL_MARINO' in pg_get_constraintdef(oid))>0 AS lista FROM pg_constraint WHERE conrelid='seguridad.cuenta_personal'::regclass AND conname='ck_cuenta_tema' AND contype='c'`);
 if(r?.lista!==true)throw Object.assign(Error('Falta migracion 026'),{code:'MIGRACION_026_REQUERIDA'});
}
// Only the first fictitious acceptance account: write every supported preference and restore original in finally.
export async function checkThemePreferences(call,token,profile){
 const values=['CLARO','OSCURO','AZUL_MARINO','AUTOMATICO'];
 if(!values.includes(profile.tema)||!['es','en'].includes(profile.idioma))throw Error('Preferencia original no valida');
 const original={idioma:profile.idioma,tema:profile.tema};
 const change=async tema=>{
  const result=await call('cuenta/preferencias','PATCH',token,{idioma:original.idioma,tema});
  if(result?.tema!==tema||result?.idioma!==original.idioma||result?.id!==profile.id)throw Error('Preferencia no confirmada');
  const read=await call('cuenta/perfil','GET',token);
  if(read?.tema!==tema||read?.idioma!==original.idioma||read?.id!==profile.id)throw Error('Preferencia no persistida');
 };
 try{for(const value of values)await change(value);await call('cuenta/preferencias','PATCH',token,{idioma:original.idioma,tema:'INVALIDO'},400);}
 finally{await change(original.tema);}
}
// API regression works against the ephemeral server created by this process, never a preexisting 3000 listener.
export async function checkAccount(call,credentials,periods,verifyThemes=false){
 const login=await call('cuenta/sesion','POST',undefined,credentials);
 const token=login?.token;
 if(typeof token!=='string'||!token)throw Error('Sesion no emitida');
 const covered=[];
 try{
  if(login.perfil?.correo!==credentials.correo||!Array.isArray(login.perfil.permisos))throw Error('Perfil incorrecto');
  const profile=await call('cuenta/perfil','GET',token);
  if(profile.id!==login.perfil.id)throw Error('Sesion no corresponde al titular');
  if(verifyThemes)await checkThemePreferences(call,token,profile);
  for(const [kind,permission] of [['especial','SOL_CASOS_CONSULTAR_BETA'],['tramite','SOL_TRAMITES_CONSULTAR_BETA']]){
   const allowed=login.perfil.permisos.includes(permission);
   const catalog=await call(`solicitudes/${kind}/periodos`,'GET',token,undefined,allowed?200:403);
   if(allowed){if(!catalogIncludes(catalog,periods))throw Error('Catalogo API incompleto');covered.push(kind);}
  }
 }finally{await call('cuenta/salir','POST',token);}
 await call('cuenta/perfil','GET',token,undefined,401);
 return covered;
}
async function safeDirectory(path,required=true){
 try{const st=await lstat(path);if(!st.isDirectory()||st.isSymbolicLink())throw Error('Directorio de aceptacion no valido');}
 catch(e){if(required||e.code!=='ENOENT')throw e;}
}
async function run(){
 const mode=process.argv[2];if(process.argv.length!==3||!['start','status','inventory','regression','flows','profiles','faculty','poa','events','records','search','imports','assistant','analysis','stabilize','quality','backup'].includes(mode))throw Error('Modo de aceptacion no valido');
 let phase='configuracion',security,portal,app;
 try{
  const config=acceptanceConfig(process.env,homedir());Object.assign(process.env,config.env);
  await safeDirectory(config.profile);await safeDirectory(join(config.profile,'.di-beta-archivos'),false);await safeDirectory(join(config.profile,'.di-beta-mail'),false);
  console.log('Destino exigido: 127.0.0.1:5433 / direccion_informatica_pruebas; almacenamiento de aceptacion; correo y push externos desactivados; IA externa solo con opt-in de prueba en start.');
  const {Client}=require('pg');const mk=key=>new Client({connectionString:config.env[key],connectionTimeoutMillis:5000,statement_timeout:15000,application_name:'di-beta25-'+mode});
  phase='conexion_portal';portal=mk('DATABASE_URL');await portal.connect();await verifyIdentity(portal,roles.DATABASE_URL);
  phase='conexion_seguridad';security=mk('SECURITY_DATABASE_URL');await security.connect();await verifyIdentity(security,roles.SECURITY_DATABASE_URL);
  if(mode==='start'||mode==='regression'||mode==='flows'||mode==='quality'||mode==='backup'){phase='migracion_026';await checkThemeMigration(security);}
  if(mode==='profiles'||mode==='faculty'||mode==='poa'||mode==='events'||mode==='records'||(mode==='search'||mode==='imports'||(mode==='assistant'||(mode==='analysis'||mode==='stabilize')))){phase='migracion_026';await checkThemeMigration(security);phase='migracion_027';const {rows:[r]}=await security.query("SELECT EXISTS(SELECT 1 FROM seguridad.funcionalidad WHERE codigo_funcionalidad='CU13_PERFILES_BETA') AS lista");if(r?.lista!==true)throw Object.assign(Error('Falta migracion 027'),{code:'MIGRACION_027_REQUERIDA'});}
  if(mode==='faculty'||mode==='poa'||mode==='events'||mode==='records'||(mode==='search'||mode==='imports'||(mode==='assistant'||(mode==='analysis'||mode==='stabilize')))){phase='migracion_028';const {rows:[r]}=await security.query("SELECT EXISTS(SELECT 1 FROM seguridad.funcionalidad WHERE codigo_funcionalidad='CU11_12_DOCENTES_BETA') AS lista");if(r?.lista!==true)throw Object.assign(Error('Falta migracion 028'),{code:'MIGRACION_028_REQUERIDA'});}
  if(mode==='poa'||mode==='events'||mode==='records'||(mode==='search'||mode==='imports'||(mode==='assistant'||(mode==='analysis'||mode==='stabilize')))){phase='migracion_029';const {rows:[r]}=await security.query("SELECT EXISTS(SELECT 1 FROM seguridad.funcionalidad WHERE codigo_funcionalidad='CU10_POA_BETA') AS lista");if(r?.lista!==true)throw Object.assign(Error('Falta migracion 029'),{code:'MIGRACION_029_REQUERIDA'});}
  if(mode==='events'||mode==='records'||(mode==='search'||mode==='imports'||(mode==='assistant'||(mode==='analysis'||mode==='stabilize')))){phase='migracion_030';const {rows:[r]}=await security.query("SELECT count(*)::int AS n FROM seguridad.funcionalidad WHERE codigo_funcionalidad IN ('CU14_EVENTOS_BETA','CU15_AMBIENTES_BETA')");if(r?.n!==2)throw Object.assign(Error('Falta migracion 030'),{code:'MIGRACION_030_REQUERIDA'});}
  if(mode==='records'||(mode==='search'||mode==='imports'||(mode==='assistant'||(mode==='analysis'||mode==='stabilize')))){phase='migracion_031';const {rows:[r]}=await security.query("SELECT count(*)::int AS n FROM seguridad.funcionalidad WHERE codigo_funcionalidad IN ('CU16_TITULACION_BETA','CU17_INVESTIGACION_BETA')");if(r?.n!==2)throw Object.assign(Error('Falta migracion 031'),{code:'MIGRACION_031_REQUERIDA'});}
  if((mode==='search'||mode==='imports'||(mode==='assistant'||(mode==='analysis'||mode==='stabilize')))){phase='migracion_032';const {rows:[r]}=await security.query("SELECT EXISTS(SELECT 1 FROM seguridad.funcionalidad WHERE codigo_funcionalidad='CU24_BUSQUEDA_BETA') AS lista");if(r?.lista!==true)throw Object.assign(Error('Falta migracion 032'),{code:'MIGRACION_032_REQUERIDA'});}
  if(mode==='imports'||(mode==='assistant'||(mode==='analysis'||mode==='stabilize'))||(mode==='start'&&process.env.DI_BETA_IMPORTACION_LOCAL==='1')){phase='migracion_033';const {rows:[r]}=await security.query("SELECT EXISTS(SELECT 1 FROM seguridad.funcionalidad WHERE codigo_funcionalidad='CU30_IMPORTACION_BETA') AS lista");if(r?.lista!==true)throw Object.assign(Error('Falta migracion 033'),{code:'MIGRACION_033_REQUERIDA'});}
  if((mode==='assistant'||(mode==='analysis'||mode==='stabilize'))){phase='migracion_034';const {rows:[r]}=await security.query("SELECT EXISTS(SELECT 1 FROM seguridad.funcionalidad WHERE codigo_funcionalidad='CU31_ASISTENTE_BETA') AS lista");if(r?.lista!==true)throw Object.assign(Error('Falta migracion 034'),{code:'MIGRACION_034_REQUERIDA'});}
  if((mode==='analysis'||mode==='stabilize')||(mode==='start'&&process.env.DI_BETA_ASISTENTE_DOCUMENTAL_LOCAL==='1')){phase='migracion_035';const {rows:[r]}=await security.query("SELECT to_regprocedure('asistencia.fn_adjunto_privado_cu31_beta(bigint,bigint,bigint,bigint,text,text,varchar,bigint,varchar)') IS NOT NULL AS lista");if(r?.lista!==true)throw Object.assign(Error('Falta migracion 035'),{code:'MIGRACION_035_REQUERIDA'});}
  if((mode==='analysis'||mode==='stabilize')||(mode==='start'&&process.env.DI_BETA_ASISTENTE_DOCUMENTAL_LOCAL==='1')){phase='migracion_036';const {rows:[r]}=await security.query(`SELECT EXISTS(SELECT 1 FROM pg_proc p WHERE p.oid=to_regprocedure('asistencia.fn_adjunto_fuente_final()') AND p.prosecdef AND pg_get_userbyid(p.proowner)='di_pruebas_propietario' AND p.proconfig=ARRAY['search_path=pg_catalog'] AND NOT has_function_privilege(current_user,p.oid,'EXECUTE')) AND NOT has_any_column_privilege(current_user,'asistencia.mensaje_archivo','SELECT,INSERT,UPDATE,REFERENCES') AND NOT has_table_privilege(current_user,'asistencia.mensaje_archivo','DELETE,TRUNCATE,TRIGGER') AS lista`);if(r?.lista!==true)throw Object.assign(Error('Falta corrección de permisos 036 o aislamiento no reconocido'),{code:'MIGRACION_036_REQUERIDA'});}
  if(['start','records','search','assistant','analysis','stabilize'].includes(mode)){phase='migracion_037';const {rows:[r]}=await security.query(`SELECT EXISTS(SELECT 1 FROM pg_constraint WHERE conrelid='administrativo.antecedente_titulacion'::regclass AND conname='fk_titulacion_periodo_gestion_r03' AND convalidated AND contype='f') AND has_column_privilege(current_user,'administrativo.antecedente_titulacion','id_periodo_academico','UPDATE') AS lista`);if(r?.lista!==true)throw Object.assign(Error('Falta migracion 037'),{code:'MIGRACION_037_REQUERIDA'});}
  if(['start','assistant','analysis','stabilize'].includes(mode)){phase='migracion_038';const {rows:[r]}=await security.query(`SELECT to_regclass('asistencia.aceptacion_condiciones') IS NOT NULL AND has_column_privilege(current_user,'asistencia.conversacion','titulo_conversacion','UPDATE') AND NOT has_column_privilege(current_user,'asistencia.conversacion','id_cuenta','UPDATE') AS lista`);if(r?.lista!==true)throw Object.assign(Error('Falta migracion 038'),{code:'MIGRACION_038_REQUERIDA'});}
  if(['start','assistant','analysis','stabilize','flows'].includes(mode)){phase='migracion_039';const {rows:[r]}=await security.query(`SELECT EXISTS(SELECT 1 FROM seguridad.rol WHERE codigo_rol='CFG_ASISTENTE_BETA' AND tipo_rol='CONFIGURABLE' AND NOT es_protegido) AS lista`);if(r?.lista!==true)throw Object.assign(Error('Falta migracion 039'),{code:'MIGRACION_039_REQUERIDA'});}

  if(mode==='analysis')process.env.DI_BETA_ASISTENTE_DOCUMENTAL_LOCAL='1';else if(mode!=='start')delete process.env.DI_BETA_ASISTENTE_DOCUMENTAL_LOCAL;
  if(mode!=='start'){delete process.env.DI_BETA_GROQ_FREE;delete process.env.DI_BETA_GROQ_SYNTHETIC;delete process.env.DI_BETA_GROQ_KEY;process.env.DI_BETA_IA_GENERAL_LOCAL='0';delete process.env.DI_BETA_IA_MODELO_LOCAL;}
  if(mode==='imports')process.env.DI_BETA_IMPORTACION_LOCAL='1';else if(mode!=='start')delete process.env.DI_BETA_IMPORTACION_LOCAL;
  phase='conteos';const {periods,summary,publicRows}=await readSummary(security,portal);
  const identified=fixturePeriods(periods)&&(summary.cuentas>0||summary.solicitudes>0||summary.publicaciones>0);
  if(!identified){console.error('Carga B24 no identificada: faltan periodos o marcadores. No se recrearan datos.');if(mode==='start'||mode==='regression'||mode==='flows'||mode==='profiles'||mode==='faculty'||mode==='poa'||mode==='events'||mode==='records'||(mode==='search'||mode==='imports'||(mode==='assistant'||(mode==='analysis'||mode==='stabilize')))||mode==='quality'||mode==='backup')throw Error('Carga B24 no identificada');if(mode==='status')process.exitCode=1;}
  if(mode==='inventory'){
   phase='inventario';const report=await inventoryForClient(security,join(config.profile,'.di-beta-archivos'));console.log(JSON.stringify(report,null,2));if(inventoryHasIssues(report))process.exitCode=1;return;
  }
  if(mode==='status'){
   const sessions=[];for(const [client,name] of [[portal,'di-beta-portal'],[security,'di-beta-seguridad'],[security,'di-beta-avisos']]){const {rows:[r]}=await client.query('SELECT count(*)::int conexiones FROM pg_stat_activity WHERE datname=current_database() AND usename=current_user AND application_name=$1',[name]);sessions.push({servicio:name,conexiones:r.conexiones});}console.table(sessions);console.log('Conexiones observadas en 5433; no prueban por si solas la identidad del listener HTTP.');return;
  }
  if(mode==='backup'){
   phase='respaldo';await createBackup({security,portal,profile:config.profile,root,summary,periods,env:process.env});return;
  }
  if(mode==='stabilize'||mode==='regression'||mode==='flows'||mode==='profiles'||mode==='faculty'||mode==='poa'||mode==='events'||mode==='records'||(mode==='search'||mode==='imports'||(mode==='assistant'||mode==='analysis'))||mode==='quality'){
   phase='credenciales';const path=join(config.profile,'credenciales-beta24.txt');const st=await lstat(path);if(!st.isFile()||st.isSymbolicLink()||st.nlink!==1||st.size>8192)throw Error('Archivo de credenciales no valido');
   const credentials=parseCredentials(await readFile(path,'utf8'));
   let directorCredentials;
   if(mode==='stabilize'||mode==='flows'||mode==='profiles'||mode==='faculty'||mode==='poa'||mode==='events'||mode==='records'||(mode==='search'||mode==='imports'||(mode==='assistant'||mode==='analysis'))){
    const correo=process.env.BETA_FLOW_DIRECTOR_EMAIL,contrasena=process.env.BETA_FLOW_DIRECTOR_PASSWORD;
    if(process.env.BETA_FLOW_CONFIRM!=='PROBAR-5433'||!correo||!contrasena)throw Error('Confirmacion y credenciales de Director requeridas');
    directorCredentials={correo,contrasena};delete process.env.BETA_FLOW_DIRECTOR_PASSWORD;delete process.env.BETA_FLOW_DIRECTOR_EMAIL;delete process.env.BETA_FLOW_CONFIRM;
   }
   const {verificarHash}=require(join(root,'backend','dist','packages','pk01-usuarios-seguridad','business','access.model.js'));
   let valid=true;for(const c of credentials){const {rows:[r]}=await security.query('SELECT estado_cuenta estado,correo_verificado_en IS NOT NULL verificado,hash_contrasena hash FROM seguridad.cuenta_personal WHERE lower(btrim(correo_institucional))=$1',[c.correo]);const ok=r?.estado==='ACTIVA'&&r.verificado===true&&await verificarHash(c.contrasena,r.hash);console.log(`${mode==='stabilize'?'Cuenta B24 '+(credentials.indexOf(c)+1):c.correo}: credencial almacenada ${ok?'OK':'NO VALIDA'}`);valid&&=!!ok;}
   if(!valid)throw Error('Las credenciales B24 no coinciden con el estado actual; no se intentara iniciar sesion');
   phase='api_temporal';const {bootstrap}=require(join(root,'backend','dist','main.js'));app=await bootstrap(0,true);const addr=app.getHttpServer().address();if(!addr||addr.address!=='127.0.0.1'||!addr.port)throw Error('API temporal no aislada');
   const call=async(path,method='GET',token,body,expected=200)=>{const response=await fetch(`http://127.0.0.1:${addr.port}/api/${path}`,{method,redirect:'error',headers:{...(token?{Authorization:'Bearer '+token}:{}),...(body?{'Content-Type':'application/json'}:{})},...(body?{body:JSON.stringify(body)}:{}),signal:AbortSignal.timeout(15000)});if(response.status!==expected)throw Object.assign(Error('Respuesta API inesperada'),{code:`HTTP_${response.status}_ESPERADO_${expected}`});if(expected===200||expected===201)return response.json();await response.body?.cancel();return undefined;};
   if(mode==='quality'){
    phase='calidad_b30';await runQuality({call,credentials,publicRows,periods,report:async evidence=>{const name=`calidad-beta30-${randomUUID()}.json`;await writeFile(join(config.profile,name),JSON.stringify(evidence,null,2),{flag:'wx',mode:0o600});for(const scenario of evidence.escenarios){console.log(`${scenario.sesionesInternas} sesiones internas / ${scenario.visitantes} visitantes`);console.table(scenario.resultados);}console.log(`Evidencia B30: ${name}; errores de cierre: ${evidence.erroresCierre}`);}});console.log('CALIDAD API B30 OK');return;
   }
   if(mode==='stabilize'||mode==='flows'||mode==='profiles'||mode==='faculty'||mode==='poa'||mode==='events'||mode==='records'||(mode==='search'||mode==='imports'||(mode==='assistant'||mode==='analysis'))){
    phase=mode==='analysis'?'analisis_c2a09':mode==='assistant'?'asistente_c2a08':mode==='imports'?'importacion_c2a07':mode==='search'?'busqueda_c2a06':mode==='records'?'antecedentes_c2a05':mode==='events'?'eventos_c2a04':mode==='poa'?'poa_c2a03':mode==='faculty'?'docentes_c2a02':mode==='profiles'?'perfiles_c2a01':'flujos_b29';
    const binary=async(path,method,token,expected,upload)=>{
     const r=await fetch(`http://127.0.0.1:${addr.port}/api/${path}`,{method,redirect:'error',headers:{...(token?{Authorization:'Bearer '+token}:{}),...(upload?{'Content-Type':'application/octet-stream',...upload.headers}:{})},...(upload?{body:upload.bytes}:{}),signal:AbortSignal.timeout(30000)});
     if(r.status!==expected)throw Object.assign(Error('Respuesta binaria inesperada'),{code:`HTTP_${r.status}_ESPERADO_${expected}`});
     if(expected===201)return r.json();if(expected===200){if(r.headers.get('content-type')?.split(';')[0]!=='application/octet-stream')throw Error('Tipo de descarga inesperado');return Buffer.from(await r.arrayBuffer());}await r.body?.cancel();
    };
    if(mode==='stabilize'){phase='estabilizacion_c2r07';await runStabilization({call,binary,credentials,directorCredentials,security,inventory:()=>inventoryForClient(security,join(config.profile,'.di-beta-archivos')),report:async evidence=>{const name=`estabilizacion-c2r07-${randomUUID()}.json`;await writeFile(join(config.profile,name),JSON.stringify(evidence,null,2),{flag:'wx',mode:0o600});console.log(JSON.stringify({completado:evidence.completado,cuentasB24:evidence.cuentasB24,sesionesCreadas:evidence.sesionesCreadas,sesionesCerradas:evidence.sesionesCerradas,denegaciones:evidence.denegaciones,denegacionesPorCuenta:evidence.denegacionesPorCuenta,originalesConversacionales:evidence.originalesConversacionales,tareasImportacion:evidence.tareasImportacion,referenciasAntes:evidence.inventarioAntes.referencias,referenciasDespues:evidence.inventarioDespues.referencias,verificadasDespues:evidence.inventarioDespues.verificadas,inventarioEstable:evidence.inventarioEstable,archivosSinReferenciaConservados:evidence.archivosSinReferenciaConservados},null,2));console.log(`Evidencia R07: ${name}`);}});return;}
    if(mode==='analysis'){await runAnalysis({call,binary,credentials,directorCredentials,security});return;}
    if(mode==='assistant'){if(process.env.DI_BETA_R06_AISLAMIENTO==='1'){await runAssistantIsolation({call,credentials,directorCredentials});}else await runAssistant({call,credentials,directorCredentials,security});return;}
    if(mode==='imports'){await runImport({call,binary,credentials,directorCredentials});return;}
    if(mode==='search'){await runSearch({call,binary,credentials,directorCredentials});return;}
    if(mode==='records'){await runAcademicRecords({call,binary,credentials,directorCredentials});return;}
    if(mode==='events'){await runEvents({call,binary,credentials,directorCredentials});return;}
    if(mode==='poa'){await runPoa({call,binary,credentials,directorCredentials});return;}
    if(mode==='faculty'){await runFaculty({call,binary,credentials,directorCredentials,periods});return;}
    if(mode==='profiles'){await runProfiles({call,binary,credentials,directorCredentials});return;}
    await runFlows({call,binary,profile:config.profile,credentials,periods,directorCredentials});return;
   }
   const covered=new Set();let passed=0;for(const c of credentials){phase='api_'+c.correo.split('@')[0];for(const k of await checkAccount(call,c,periods,passed===0))covered.add(k);passed++;console.log(`${c.correo}: inicio, perfil, permisos y cierre OK`);}
   if(!covered.has('especial')||!covered.has('tramite'))throw Error('No se cubrieron ambos catalogos autorizados');
   phase='portal';if(!publicRows.length)throw Error('No existen publicaciones B24 vigentes');const listed=await call('publicaciones');if(!Array.isArray(listed)||!listed.length)throw Error('Listado publico vacio');
   // Compare public metadata with the restricted view, including rows without cover.
   let covers=0,attachments=0;const seen=new Set();
   for(const row of [...listed,...publicRows]){if(seen.has(row.id))continue;seen.add(row.id);
    const detail=await call(`publicaciones/${row.id}`);if(detail.id!==row.id||detail.titulo!==row.titulo)throw Error('Publicacion inconsistente');
    const expected=(await portal.query(`SELECT id_archivo::text id,nombre_original nombre,tamano_bytes::text tamano,tipo_contenido mime FROM transversal.vw_adjuntos_publicos_beta WHERE id_version_publicacion=$1 ORDER BY orden_archivo,id_archivo LIMIT 5`,[row.id])).rows;
    const same=(a,b)=>!!a&&!!b&&['id','nombre','tamano','mime'].every(k=>a[k]===b[k]);
    if(!Array.isArray(detail.adjuntos)||detail.adjuntos.length!==expected.length||!expected.every((a,i)=>same(a,detail.adjuntos[i])))throw Error('Adjuntos publicos inconsistentes');
    attachments+=expected.length;
    if(listed.some(p=>p.id===row.id)){const cover=expected.find(a=>['image/png','image/jpeg'].includes(a.mime))??null;if(cover?!same(cover,row.portada):row.portada!==null)throw Error('Portada publica inconsistente');}
    const image=expected.find(a=>['image/png','image/jpeg'].includes(a.mime));
    if(image){const response=await fetch(`http://127.0.0.1:${addr.port}/api/publicaciones/${row.id}/adjuntos/${image.id}`,{redirect:'error',signal:AbortSignal.timeout(180000)});if(!response.ok||response.headers.get('content-type')?.split(';')[0]!=='application/octet-stream')throw Error('Imagen publica no disponible');const bytes=Buffer.from(await response.arrayBuffer());const {detectarArchivo}=require(join(root,'backend','dist','packages','pk02-documental-solicitudes','business','archivos.model.js'));if(bytes.length!==Number(image.tamano)||detectarArchivo(image.nombre,bytes)?.mime!==image.mime)throw Error('Imagen publica inconsistente');covers++;}
   }
   console.log(`Metadatos publicos OK: ${attachments} adjuntos; ${covers} originales de imagen comprobados.${covers===0?' Sin imagenes publicas en las versiones revisadas; falta prueba real de imagen.':''}`);
   console.log(`REGRESION OK: ${passed}/6 sesiones, cuatro preferencias verificadas y restauradas en una cuenta ficticia, ambos catalogos y ${publicRows.length} detalles publicos B24.`);return;
  }
  phase='arranque';await security.end();security=undefined;await portal.end();portal=undefined;
  const {bootstrap}=require(join(root,'backend','dist','main.js'));await bootstrap(3000,true);console.log('BACKEND DE ACEPTACION 5433 ACTIVO en http://127.0.0.1:3000. Ctrl+C detiene el backend.');
 }catch(e){const code=typeof e?.code==='string'&&/^[A-Z0-9_]{1,40}$/.test(e.code)?` (${e.code})`:'';console.error(`Aceptacion interrumpida: ${phase}${code}. Revise el destino, datos y requisitos del modo. No se repetira la carga.`);process.exitCode=1;}
 finally{if(app)await app.close().catch(()=>{process.exitCode=1;});if(security)await security.end().catch(()=>{process.exitCode=1;});if(portal)await portal.end().catch(()=>{process.exitCode=1;});}
}
if(process.argv[1]&&resolve(process.argv[1])===fileURLToPath(import.meta.url))run().catch(()=>{console.error('Configuracion de aceptacion invalida.');process.exitCode=1;});
