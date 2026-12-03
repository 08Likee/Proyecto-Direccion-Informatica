// Local acceptance data only. All business writes pass through the real Nest API.
import { createRequire } from 'node:module';
import { fileURLToPath } from 'node:url';
import { homedir } from 'node:os';
import { join } from 'node:path';
import { appendFile,open,lstat,readdir,readFile,unlink } from 'node:fs/promises';
import { randomBytes } from 'node:crypto';
import { acceptanceUrl,acceptanceHome,studentPlan,publicationPlan,fixturePdf,fixturePng,types } from './datos-aceptacion-beta.mjs';
const require=createRequire(new URL('../backend/package.json',import.meta.url));
const root=fileURLToPath(new URL('../',import.meta.url));
let app,db,portal,token,base,step='preflight',journal;
const fail=msg=>{throw Error(msg);};
const id=v=>typeof v==='string'&&/^[1-9]\d{0,18}$/.test(v)&&BigInt(v)<=9223372036854775807n;
const record=async (kind,data)=>{await appendFile(journal,JSON.stringify({kind,...data})+'\n',{encoding:'utf8',mode:0o600});};
async function verify(client,role){await client.connect();const {rows:[r]}=await client.query(`SELECT current_database()='direccion_informatica_pruebas' AND inet_server_port()=5433 AND inet_server_addr()='127.0.0.1'::inet AND session_user=$1 AND current_user=$1 AS correcto, NOT (rolsuper OR rolcreatedb OR rolcreaterole OR rolreplication OR rolbypassrls) AND rolcanlogin AS limitado FROM pg_roles WHERE rolname=session_user`,[role]);if(!r?.correcto||!r.limitado)fail('Identidad o privilegios de PostgreSQL incorrectos');}
async function run(){
 if(process.argv.slice(2).join(' ')!=='--confirmar-5433 --backend-detenido')fail('Se requiere confirmacion explicita de instancia 5433 y backend detenido');
 // Never read .env to establish the target. Both explicit URLs must be present and exact.
 const home=acceptanceHome(homedir(),process.env.LOCALAPPDATA);
 const st=await lstat(home);if(!st.isDirectory()||st.isSymbolicLink())fail('Directorio de aceptacion no valido');
 const security=acceptanceUrl(process.env.SECURITY_DATABASE_URL,'di_beta_seguridad'),pub=acceptanceUrl(process.env.DATABASE_URL,'di_beta_portal');
 const correo=process.env.BETA_DIRECTOR_EMAIL,contrasena=process.env.BETA_DIRECTOR_PASSWORD;if(!correo||!contrasena)fail('Faltan credenciales de Director ficticio');
 Object.assign(process.env,{SECURITY_DATABASE_URL:security,DATABASE_URL:pub,DI_BETA_MAIL_CAPTURE:'1',DI_BETA_NOTICE_MAIL:'0',DI_BETA_SECURITY_MAIL:'0',DI_BETA_PUSH:'0',BETA_PUBLICAR_REGISTRO_UNIVERSITARIO:'0'});
 const {Client}=require('pg');db=new Client({connectionString:security,connectionTimeoutMillis:3000,statement_timeout:10000});portal=new Client({connectionString:pub,connectionTimeoutMillis:3000,statement_timeout:10000});await verify(db,'di_beta_seguridad');await verify(portal,'di_beta_portal');
 const periods=(await db.query("SELECT id_periodo_academico::text id,identificacion_periodo nombre FROM academico.periodo_academico WHERE identificacion_periodo LIKE 'B24 FICTICIO %' ORDER BY identificacion_periodo")).rows;if(periods.length!==6||periods.some((p,i)=>p.nombre!==`B24 FICTICIO 0${i+1}`||!id(p.id)))fail('Se requieren los seis periodos B24 del script SQL');
 const already=(await db.query("SELECT EXISTS(SELECT 1 FROM seguridad.rol WHERE nombre LIKE 'B24 %') OR EXISTS(SELECT 1 FROM seguridad.cuenta_personal WHERE identificador_personal LIKE 'B24-%') OR EXISTS(SELECT 1 FROM administrativo.correspondencia WHERE numero_referencia LIKE 'B24-%') OR EXISTS(SELECT 1 FROM administrativo.solicitud_estudiantil WHERE registro_universitario LIKE 'B24-%') OR EXISTS(SELECT 1 FROM transversal.version_publicacion WHERE titulo LIKE 'B24 PRUEBA%') AS existe")).rows[0].existe;if(already)fail('Ya existen registros B24; no se repetira la carga');
 // A distinct exclusive journal prevents repeated runs, including after ambiguous HTTP outcomes.
 const journalPath=join(home,'carga-beta24.jsonl');const lock=await open(journalPath,'wx',0o600);await lock.close();journal=journalPath;await record('inicio',{puerto:5433,fecha:new Date().toISOString()});
 step='arranque de API temporal';const {bootstrap}=require(join(root,'backend','dist','main.js'));app=await bootstrap(0);const addr=app.getHttpServer().address();if(!addr||addr.address!=='127.0.0.1'||!addr.port)fail('API temporal no aislada');base=`http://127.0.0.1:${addr.port}/api/`;
 const call=async(path,method='GET',body,options={})=>{step=options.label??`${method} ${path}`;const t=options.anonymous?'':(options.token??token);const r=await fetch(base+path,{method,redirect:'error',headers:{...(t?{Authorization:'Bearer '+t}:{}),...(options.bytes?{'Content-Type':'application/octet-stream',...options.headers}:body===undefined?{}:{'Content-Type':'application/json'})},...(options.bytes?{body:options.bytes}:body===undefined?{}:{body:JSON.stringify(body)}),signal:AbortSignal.timeout(120000)});if(!r.ok)fail(`HTTP ${r.status}`);return r.status===204?null:await r.json();};
 const login=await call('cuenta/sesion','POST',{correo,contrasena},{anonymous:true});token=login.token;if(!token||!login.perfil.roles.includes('DIRECTOR'))fail('Se requiere titular Director ficticio');
 const permGroups=[['CU05_CONSULTAR_CORRESPONDENCIA_BETA','CU05_REGISTRAR_CORRESPONDENCIA_BETA','CU05_DOCUMENTOS_CORRESPONDENCIA_BETA','CU05_SEGUIMIENTO_CORRESPONDENCIA_BETA','AVISOS_PROPIOS_BETA'],['SOL_CASOS_CONSULTAR_BETA','SOL_CASOS_REGISTRAR_BETA','SOL_CASOS_DOCUMENTOS_BETA','SOL_TRAMITES_CONSULTAR_BETA','SOL_TRAMITES_REGISTRAR_BETA','SOL_TRAMITES_DOCUMENTOS_BETA','AVISOS_PROPIOS_BETA'],['PUBLICACIONES_CONSULTAR_BETA','PUBLICACIONES_PREPARAR_BETA','AVISOS_PROPIOS_BETA']];
 const perms=(await db.query('SELECT id_permiso::text id,codigo_permiso codigo FROM seguridad.permiso WHERE disponible AND NOT reservado_director')).rows;
 const roles=[];for(const [i,group] of permGroups.entries()){const ids=group.map(code=>perms.find(p=>p.codigo===code)?.id);if(ids.some(x=>!id(x)))fail('Catalogo de permisos incompleto');const nombre=['B24 Apoyo documental','B24 Registro estudiantil','B24 Preparacion publicaciones'][i];const r=await call('cuenta/roles','POST',{nombre,descripcion:'Rol de aceptacion ficticio, sin atribuciones reservadas',permisos:ids,confirmar:true});const found=(await db.query('SELECT codigo_rol codigo FROM seguridad.rol WHERE id_rol=$1',[r.id])).rows[0];roles.push(found.codigo);await record('rol',{id:r.id,nombre});}
 console.log('3 roles ficticios creados.');
 const mailbox=join(home,'.di-beta-mail');const credFile=join(home,'credenciales-beta24.txt');const cf=await open(credFile,'wx',0o600);await cf.close();
 const staffNames=['Alba Prueba Oficina','Bruno Prueba Archivo','Clara Prueba Registro','Dario Prueba Registro','Elena Prueba Difusion','Fabian Prueba Coordinacion','Gabriela Prueba Pendiente','Hugo Prueba Pendiente'];
 for(let i=0;i<8;i++){
  const correo=`b24-personal-${i+1}@example.invalid`,rol=i<5?roles[Math.floor(i/2)]:i===5?'COORDINADOR':'PERSONAL_APOYO';
  const r=await call('cuenta/administracion','POST',{nombre:staffNames[i],correo,identificador:`B24-P-${i+1}`,rol,confirmar:true});await record('cuenta',{id:r.id,correo,estado:'PENDIENTE_ACTIVACION'});if(r.invitacion!=='CAPTURADA_LOCAL')fail('No se capturo la invitacion local');
  if(i>=6)continue;
  step=`Activacion cuenta B24 ${i+1}`;const matches=[];for(const f of await readdir(mailbox)){if(!f.endsWith('.txt'))continue;const content=await readFile(join(mailbox,f),'utf8');if(!content.includes(`Para: ${correo}\n`)||!content.includes('Tipo: ACTIVACION\n'))continue;const link=/Enlace individual: (\S+)/.exec(content)?.[1];if(!link)continue;const t=new URLSearchParams(new URL(link).hash.slice(1)).get('token');if(t&&/^[A-Za-z0-9_-]{43}$/.test(t))matches.push({f,t});}if(matches.length!==1)fail('Invitacion no identificada de forma unica');
  const pass=`Aa1!${randomBytes(16).toString('hex')}`;await appendFile(credFile,`${correo} | ${pass} | ${staffNames[i]}\n`,{encoding:'utf8',mode:0o600});
  await call('cuenta/credencial-inicial','POST',{tipo:'ACTIVACION',token:matches[0].t,correo,contrasena:pass,confirmacion:pass},{anonymous:true,label:`Activacion B24 ${i+1}`});await record('activacion',{id:r.id});await unlink(join(mailbox,matches[0].f));
 }
 console.log('8 cuentas creadas: 6 activas, 2 pendientes. Credenciales locales fuera de Git.');
 const today=new Intl.DateTimeFormat('en-CA',{timeZone:'America/La_Paz',year:'numeric',month:'2-digit',day:'2-digit'}).format(new Date());
 const dateAgo=n=>{const d=new Date(today+'T12:00:00Z');d.setUTCDate(d.getUTCDate()-n);return d.toISOString().slice(0,10);};
 const upload=(path,name,bytes,datos,rev)=>call(path,'POST',undefined,{bytes,headers:{'x-beta-nombre':encodeURIComponent(name),'x-beta-confirmado':'true',...(datos?{'x-beta-datos':encodeURIComponent(JSON.stringify(datos))}:{}),...(rev?{'x-beta-revision':String(rev)}:{})}});
 const themes=['Solicitud de informacion de horarios','Coordinacion de taller de programacion','Remision de informe de actividades','Consulta de disponibilidad de ambiente','Entrega de antecedentes administrativos','Invitacion a reunion academica','Seguimiento de documentacion','Comunicacion de ajuste de cronograma'];
 const corr=[];for(let i=0;i<50;i++){
  const sentido=i<30?'ENTRANTE':'SALIENTE',ref=`B24-C-${String(i+1).padStart(3,'0')}`,asunto=themes[i%themes.length],fecha=dateAgo(i<30?60-i:20-(i-30));
  const data={sentido,tipo:['OFICIO','CARTA','CIRCULAR','MEMORANDO','OTRO'][i%5],referencia:ref,asunto:`${ref} - ${asunto}`,fecha,remitente:sentido==='ENTRANTE'?'Unidad ficticia de apoyo academico':'Direccion ficticia de Informatica',destinatario:sentido==='ENTRANTE'?'Direccion ficticia de Informatica':'Unidad ficticia de apoyo academico',modalidad:'DIGITAL',requiereRespuesta:i<20,confirmado:true,coincidencias:[]};
  const doc=i<30?fixturePdf(asunto,[`Referencia: ${ref}`,`Fecha de recepcion o emision: ${fecha}`,`Origen: ${data.remitente}`,`Destino: ${data.destinatario}`,'Se remite el presente antecedente para ensayar el registro y seguimiento documental.','Solicitamos revisar la informacion y confirmar la recepcion cuando corresponda.']):fixturePng(i);
  const r=await upload('archivos/correspondencia/nueva',`${ref}.${i<30?'pdf':'png'}`,doc,data);corr.push(r.id);await record('correspondencia',{id:r.id,referencia:ref,sentido,archivo:i<30?'pdf':'png'});
 }
 for(let i=0;i<50;i++){await call(`correspondencia/${corr[i]}/actuaciones`,'POST',{tipo:i<30?'RECEPCION':'DESPACHO',fecha:today,observacion:'Actuacion ficticia de aceptacion',relacionada:null,confirmado:true});await record('actuacion',{id:corr[i],tipo:i<30?'RECEPCION':'DESPACHO'});}
 for(let i=0;i<10;i++){await call(`correspondencia/${corr[i]}/actuaciones`,'POST',{tipo:'RESPUESTA',fecha:today,observacion:'Respuesta ficticia de aceptacion',relacionada:corr[30+i],confirmado:true});await record('actuacion',{id:corr[i],tipo:'RESPUESTA'});}
 console.log('50 correspondencias y 60 actuaciones creadas.');
 const accepted=new Map();for(const p of studentPlan()){
  const kind=p.tipo==='CASO_ESPECIAL'?'especial':'tramite',path=`solicitudes/${kind}`,fecha=dateAgo(p.periodIndex<2?360+p.periodIndex*30+p.index%20:15+p.index%60);
  const datos={tipo:p.tipo,registro:p.registro,nombre:p.nombre,fecha,modalidad:p.modalidad,periodo:periods[p.periodIndex].id};
  const ref=p.registro,doc=fixturePdf(`Solicitud ${p.tipo.replaceAll('_',' ')}`,[`Registro ficticio: ${ref}`,`Estudiante: ${p.nombre}`,`Fecha: ${fecha}`,`Modalidad: ${p.modalidad}`,`Periodo: ${periods[p.periodIndex].nombre}`,'Solicito la revision de este expediente de ensayo por el personal autorizado.','Los antecedentes y la decision que se registren no tienen efectos academicos reales.']);
  const r=p.digital?await upload(`archivos/${kind}/nueva`,`${ref}.pdf`,doc,datos):await call(path,'POST',{datos,respaldo:{nombre:`Carta fisica de prueba ${ref}`,referencia:`ARCHIVO FICTICIO B24 / ${ref}`},confirmado:true});await record('solicitud',{id:r.id,registro:ref,tipo:p.tipo,estado:'PENDIENTE',digital:p.digital});
  if(p.estado!=='PENDIENTE'){const docs=await call(`${path}/${r.id}/respaldos`);if(docs.length!==1)fail('Respaldo inicial no unico');await call(`${path}/${r.id}/decision`,'POST',{anterior:datos,resultado:p.estado,fundamento:p.estado==='ACEPTADO'?'Caso ficticio conforme al escenario de prueba; sin efecto academico.':'Caso ficticio rechazado para comprobar historial y filtros; sin efecto academico.',respaldo:docs[0].id,revisado:true,confirmado:true,...(kind==='tramite'&&p.estado==='ACEPTADO'?{referenciaRequisitos:'B24 - Referencia exclusivamente ficticia de ensayo, no normativa UAGRM'}:{})});await record('decision',{id:r.id,estado:p.estado});if(p.estado==='ACEPTADO'){const key=`${p.tipo}:${p.periodIndex}`;const list=accepted.get(key)??[];list.push({id:r.id,registro:ref});accepted.set(key,list);}}
  if((p.index+1)%20===0)console.log(`${p.index+1}/100 solicitudes creadas.`);
 }
 const pubs=publicationPlan();for(const [i,p] of pubs.entries()){
  const contenido=`MATERIAL FICTICIO B24 - SIN VALIDEZ OFICIAL. ${p.tipo}: ${['Jornada de orientacion a estudiantes','Calendario de actividades de ensayo','Introduccion a herramientas informaticas','Reunion de coordinacion ficticia'][i%4]}. Este anuncio existe solamente para verificar el portal local. No representa fechas ni convocatorias oficiales.`;
  const r=await call('servicios/publicaciones','POST',{datos:{tipo:p.tipo,titulo:p.titulo,contenido},confirmado:true});await record('publicacion',{id:r.id,titulo:p.titulo,estado:'BORRADOR'});let rev=1;
  if(p.digital){await upload(`servicios/publicaciones/${r.id}/adjuntos`,`B24-PUB-${i+1}.pdf`,fixturePdf(p.titulo,[contenido,'Lugar y fecha: datos de ensayo sin convocatoria real.']),undefined,rev);rev++;await record('adjunto_publicacion',{id:r.id});}
  if(p.estado!=='BORRADOR'){await call(`servicios/publicaciones/${r.id}/publicar`,'POST',{revision:rev,confirmado:true});await record('estado_publicacion',{id:r.id,estado:'PUBLICADA'});if(p.estado==='RETIRADA'){await call(`servicios/publicaciones/${r.id}/retirar`,'POST',{revision:rev,confirmado:true});await record('estado_publicacion',{id:r.id,estado:'RETIRADA'});}}
 }
 for(const tipo of types)for(let pi=0;pi<2;pi++){const alcance={tipo,periodo:periods[pi].id,modalidad:'AMBAS'};const q=new URLSearchParams(alcance);const candidates=await call(`servicios/resultados/candidatos?${q}`);const selection=accepted.get(`${tipo}:${pi}`);if(!selection?.length||candidates.pendientes!==0||candidates.limitado||selection.some(x=>!candidates.candidatos.some(c=>c.id===x.id&&c.registro===x.registro)))fail('Alcance de resultados no cerrado o incoherente');const r=await call('servicios/resultados','POST',{alcance,seleccion:selection,confirmado:true});await record('listado',{id:r.id,tipo,periodo:alcance.periodo,estado:'BORRADOR'});}
 step='verificacion final PostgreSQL';
 const summary=(await db.query(`SELECT
 (SELECT count(*)::int FROM seguridad.rol WHERE nombre LIKE 'B24 %') roles,
 (SELECT count(*)::int FROM seguridad.cuenta_personal WHERE identificador_personal LIKE 'B24-%') cuentas,
 (SELECT count(*)::int FROM seguridad.cuenta_personal WHERE identificador_personal LIKE 'B24-%' AND estado_cuenta='ACTIVA') activas,
 (SELECT count(*)::int FROM administrativo.correspondencia WHERE numero_referencia LIKE 'B24-%') correspondencias,
 (SELECT count(*)::int FROM administrativo.solicitud_estudiantil WHERE registro_universitario LIKE 'B24-%') solicitudes,
 (SELECT count(*)::int FROM administrativo.solicitud_estudiantil s JOIN administrativo.decision_solicitud_estudiantil d USING(id_solicitud_estudiantil) WHERE s.registro_universitario LIKE 'B24-%' AND d.resultado_decision='ACEPTADO') aceptadas,
 (SELECT count(*)::int FROM administrativo.solicitud_estudiantil s JOIN administrativo.decision_solicitud_estudiantil d USING(id_solicitud_estudiantil) WHERE s.registro_universitario LIKE 'B24-%' AND d.resultado_decision='RECHAZADO') rechazadas,
 (SELECT count(*)::int FROM transversal.version_publicacion WHERE titulo LIKE 'B24 PRUEBA%') publicaciones,
 (SELECT count(*)::int FROM transversal.version_publicacion WHERE tipo_publicacion='LISTADO_RESULTADOS' AND titulo LIKE '%B24 FICTICIO%' AND fecha_publicacion IS NULL) "listadosPrivados",
 (SELECT count(*)::int FROM administrativo.archivo_documental WHERE nombre_original LIKE 'B24-%.pdf' AND tipo_soporte='DIGITAL') pdf,
 (SELECT count(*)::int FROM administrativo.archivo_documental WHERE nombre_original LIKE 'B24-%.png' AND tipo_soporte='DIGITAL') png`)).rows[0];
 const expected={roles:3,cuentas:8,activas:6,correspondencias:50,solicitudes:100,aceptadas:35,rechazadas:25,publicaciones:32,listadosPrivados:10,pdf:100,png:20};
 console.log(JSON.stringify(summary,null,2));await record('conteos',summary);if(Object.entries(expected).some(([k,v])=>summary[k]!==v))fail('Conteos finales no coinciden');
 await call('cuenta/salir','POST');token=null;await record('fin',summary);console.log('Carga B24 terminada y conteos verificados.');
}
try{await run();}catch(e){console.error(`Carga interrumpida en: ${step}. ${/^HTTP \d+$/.test(e?.message??'')?e.message:'Revisar requisitos y registro local.'} No repetir ni borrar registros sin revision.`);if(journal)await record('interrupcion',{paso:step}).catch(()=>{});process.exitCode=1;}finally{if(token&&base)await fetch(base+'cuenta/salir',{method:'POST',headers:{Authorization:'Bearer '+token},signal:AbortSignal.timeout(5000)}).catch(()=>{});if(app)await app.close().catch(()=>{process.exitCode=1;});if(db)await db.end().catch(()=>{});if(portal)await portal.end().catch(()=>{});delete process.env.BETA_DIRECTOR_PASSWORD;}
