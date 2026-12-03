// Acceptance-only, synthetic writes through the ephemeral API; never changes B24 records.
import { randomBytes, randomUUID } from 'node:crypto';
import { open, appendFile, readdir, lstat, readFile, unlink } from 'node:fs/promises';
import { join } from 'node:path';
import { setTimeout as delay } from 'node:timers/promises';
import { fixturePng } from './datos-aceptacion-beta.mjs';
const ensure=(ok,code)=>{if(!ok)throw Object.assign(Error('Comprobacion de flujo fallida'),{code});};
const isId=x=>typeof x==='string'&&/^[1-9]\d{0,18}$/.test(x)&&BigInt(x)<=9223372036854775807n;
const fresh=()=>`Aa1!${randomBytes(16).toString('hex')}`;
const today=()=>new Intl.DateTimeFormat('en-CA',{timeZone:'America/La_Paz',year:'numeric',month:'2-digit',day:'2-digit'}).format(new Date());
export function capturedToken(content,correo,tipo){
 if(!content.startsWith('BUZON LOCAL DE PRUEBAS')||!content.includes(`\nPara: ${correo}\nTipo: ${tipo}\n`))return null;
 const m=/^Enlace individual: (\S+)$/m.exec(content);if(!m)return null;
 try{const u=new URL(m[1]);const p=new URLSearchParams(u.hash.slice(1));const token=p.get('token');return u.origin==='http://127.0.0.1:5173'&&u.pathname==='/'&&!u.search&&!u.username&&!u.password&&p.get('flujo')===tipo&&[...p.keys()].length===2&&/^[A-Za-z0-9_-]{43}$/.test(token??'')?token:null;}catch{return null;}
}
export async function readCapture(directory,correo,tipo,seen){
 const matches=[];for(const name of await readdir(directory)){
  if(!/^\d+-[0-9a-f-]{36}\.txt$/i.test(name)||seen.has(name))continue;
  const path=join(directory,name),st=await lstat(path);if(!st.isFile()||st.isSymbolicLink()||st.nlink!==1||st.size>8192)continue;
  const token=capturedToken(await readFile(path,'utf8'),correo,tipo);if(token)matches.push({name,token});
 }
 ensure(matches.length===1,'BUZON_NO_UNIVOCO');seen.add(matches[0].name);return matches[0].token;
}
export async function findNotice(call,token,kind,id,type,filter='todos'){
 // Bounded traversal; exact resource and event, never assume newest notification is ours.
 for(let page=1;page<=20;page++){
  const r=await call(`servicios/avisos?filtro=${filter}&pagina=${page}`,'GET',token);
  ensure(Array.isArray(r?.registros),'AVISOS_FORMATO');
  const found=r.registros.find(x=>x.categoria===kind&&x.recurso===id&&x.tipo===type);
  if(found){ensure(isId(found.id),'AVISO_ID');return found;}
  if(!r.haySiguiente)return null;
 }
 return null;
}
export async function waitNotice(call,token,kind,id,type,{timeout=180000,pause=delay,clock=Date.now}={}){
 const end=clock()+timeout;
 do{const found=await findNotice(call,token,kind,id,type,'nuevos');if(found)return found;if(clock()>=end)break;await pause(Math.max(0,Math.min(3000,end-clock())));}while(clock()<end);
 throw Object.assign(Error('Aviso no generado en plazo'),{code:'AVISO_NO_GENERADO'});
}
export function assertFixtureProfile(profile,correo,required,director=false){
 ensure(isId(profile?.id)&&profile.correo===correo&&Array.isArray(profile.roles)&&Array.isArray(profile.permisos)&&profile.roles.includes('DIRECTOR')===director&&required.every(p=>profile.permisos.includes(p)),'PERFIL_O_PERMISOS');
}
export async function checkSolicitud({call,registrar,director,outsider,period,run,record,kind,tipo,resultado,directorId}){
 const path=`solicitudes/${kind}`;
 const datos={tipo,registro:`B29-${run}-${kind==='especial'?'E':'T'}-${resultado==='ACEPTADO'?'A':'R'}`,nombre:'Estudiante Ficticio Beta',fecha:today(),modalidad:'PRESENCIAL',periodo:period};
 const body={datos,respaldo:{nombre:'Expediente ficticio de aceptacion',referencia:`PRUEBA B29 SIN VALIDEZ ${run}`},confirmado:true};
 await call(path,'POST',outsider,body,403);
 await call(path,'POST',registrar,{...body,confirmado:false},400);
 await record('intento_solicitud',{registro:datos.registro});
 const created=await call(path,'POST',registrar,body,201);ensure(isId(created?.id)&&created.estado==='PENDIENTE','ALTA_SOLICITUD');const id=created.id;
 await record('solicitud',{id,kind,registro:datos.registro});
 await call(path,'POST',registrar,body,409);
 const detail=await call(`${path}/${id}`,'GET',director);ensure(detail.estado==='PENDIENTE'&&Object.keys(datos).every(k=>datos[k]===detail[k]),'DETALLE_SOLICITUD');
 const list=await call(`${path}?registro=${encodeURIComponent(datos.registro)}`,'GET',registrar);ensure(list.registros?.some(r=>r.id===id),'LISTADO_SOLICITUD');
 await call(`${path}/${id}`,'GET',outsider,undefined,403);
 const notice=await waitNotice(call,director,kind,id,'REGISTRAR_SOLICITUD');ensure(notice.lectura===null,'AVISO_REGISTRO_YA_LEIDO');
 await call(`servicios/avisos/${notice.id}`,'PATCH',outsider,{leido:true},404);
 await call(`servicios/avisos/${notice.id}`,'PATCH',director,{leido:true});
 const read=await findNotice(call,director,kind,id,'REGISTRAR_SOLICITUD','leidos');ensure(read?.id===notice.id&&read.lectura!==null,'LECTURA_AVISO');
 ensure((await call(`${path}/${id}`,'GET',director)).estado==='PENDIENTE','LECTURA_CAMBIO_ESTADO');
 const docs=await call(`${path}/${id}/respaldos`,'GET',director);ensure(Array.isArray(docs)&&docs.length===1&&isId(docs[0].id)&&docs[0].soporte==='FISICO','RESPALDO_SOLICITUD');
 const decision={anterior:datos,resultado,fundamento:'Resultado ficticio de prueba B29 sin validez institucional',respaldo:docs[0].id,revisado:true,confirmado:true};
 await call(`${path}/${id}/decision`,'POST',registrar,decision,403);
 await call(`${path}/${id}/decision`,'POST',director,{...decision,revisado:false},400);
 if(kind==='tramite'&&resultado==='ACEPTADO'){
  await call(`${path}/${id}/decision`,'POST',director,decision,400);
  // Explicitly synthetic: validates transport/persistence, not compliance with real university rules.
  decision.referenciaRequisitos='B29 PRUEBA FICTICIA: referencia de requisitos simulada, sin validez normativa';
 }
 const resolved=await call(`${path}/${id}/decision`,'POST',director,decision,201);ensure(resolved?.estado===resultado,'RESOLUCION');
 await record('resolucion',{id,resultado});
 await call(`${path}/${id}/decision`,'POST',director,decision,409);
 const after=await call(`${path}/${id}`,'GET',registrar);ensure(after.estado===resultado&&after.decisor===directorId,'PERSISTENCIA_DECISION');
 const response=await waitNotice(call,registrar,kind,id,'RESOLVER_SOLICITUD');ensure(response.lectura===null&&response.id!==notice.id,'AVISO_RESOLUCION_INVALIDO');
 await call(`servicios/avisos/${response.id}`,'PATCH',outsider,{leido:true},404);
 await call(`servicios/avisos/${response.id}`,'PATCH',registrar,{leido:true});
 ensure((await findNotice(call,registrar,kind,id,'RESOLVER_SOLICITUD','leidos'))?.id===response.id,'LECTURA_RESOLUCION');
 await record('avisos',{id,registro:notice.id,resolucion:response.id});
 console.log(`Solicitud B29 ${kind} ${resultado}: registro, autorizacion, decision y avisos OK (id ${id}).`);
}
export async function checkInvitation({call,director,outsider,run,record,mailbox,login,logout}){
 const correo=`b29-${run}@example.invalid`,identificador=`B29-P-${run}`,contrasena=fresh();const seen=new Set();let accountId,token,completed=false;
 const body={nombre:'Personal Ficticio Beta',correo,identificador,rol:'PERSONAL_APOYO',confirmar:true};
 const redeem=t=>({tipo:'ACTIVACION',token:t,correo,contrasena,confirmacion:contrasena});
 try{
  await call('cuenta/administracion','POST',outsider,body,403);
  await record('intento_alta',{correo,identificador});
  const created=await call('cuenta/administracion','POST',director,body,201);accountId=created?.id;
  ensure(isId(accountId),'ALTA_CUENTA_ID');await record('cuenta',{id:accountId,correo});
  ensure(created.estado==='PENDIENTE_ACTIVACION'&&created.invitacion==='CAPTURADA_LOCAL'&&!('token' in created),'ALTA_INVITACION');
  const first=await readCapture(mailbox,correo,'ACTIVACION',seen);
  await call('cuenta/administracion','POST',director,body,409);
  await call('cuenta/sesion','POST',undefined,{correo,contrasena},401);
  const next=await call(`cuenta/administracion/${accountId}/invitacion`,'POST',director,{confirmar:true});ensure(next.invitacion==='CAPTURADA_LOCAL','REEMISION');
  const second=await readCapture(mailbox,correo,'ACTIVACION',seen);ensure(first!==second,'REEMISION_TOKEN');
  await call('cuenta/credencial-inicial','POST',undefined,redeem(first),400);
  await call('cuenta/credencial-inicial','POST',undefined,redeem(second));
  await call('cuenta/credencial-inicial','POST',undefined,redeem(second),400);
  const signed=await login({correo,contrasena});token=signed.token;assertFixtureProfile(signed.perfil,correo,[]);ensure(signed.perfil.id===accountId,'TITULAR_ACTIVADO');
  const {cuenta}=await call(`cuenta/administracion/${accountId}`,'GET',director);ensure(cuenta.estado==='ACTIVA'&&cuenta.identificador===identificador,'CUENTA_ACTIVA');
  const anterior={identificador:cuenta.identificador,estado:cuenta.estado,roles:cuenta.roles};
  await call(`cuenta/administracion/${accountId}`,'PATCH',director,{anterior,accion:'ESTADO',estado:'INACTIVA',confirmar:true});
  await call('cuenta/perfil','GET',token,undefined,401);await call('cuenta/sesion','POST',undefined,{correo,contrasena},401);
  await record('cuenta_inactiva',{id:accountId});completed=true;
  console.log(`Cuenta B29 ${accountId}: alta, buzon local, reemision, activacion, acceso y desactivacion OK.`);
 }finally{
  // If any intermediate check failed, preserve evidence. Do not delete accounts or retry ambiguous mutations.
  if(token)await logout(token,true);
  if(completed)for(const name of seen)await unlink(join(mailbox,name));
 }
}
export async function checkPublication({call,binary,director,preparer,run,record}){
 const data={tipo:'COMUNICADO',titulo:`B29 PRUEBA FICTICIA ${run}`,contenido:'Prueba automatizada sin convocatoria real ni validez institucional.'};
 await record('intento_publicacion',{titulo:data.titulo});
 const draft=await call('servicios/publicaciones','POST',preparer,{datos:data,confirmado:true},201);ensure(isId(draft?.id),'PUBLICACION_ID');const id=draft.id;
 await record('publicacion',{id});
 const bytes=fixturePng(29),name=`B29-${run}.png`;
 const uploaded=await binary(`servicios/publicaciones/${id}/adjuntos`,'POST',preparer,201,{bytes,headers:{'x-beta-nombre':encodeURIComponent(name),'x-beta-confirmado':'true','x-beta-revision':'1'}});
 const archivo=uploaded?.archivo;ensure(isId(archivo),'ADJUNTO_ID');await record('imagen',{id,archivo});
 const path=`publicaciones/${id}`,download=`${path}/adjuntos/${archivo}`;
 await call(path,'GET',undefined,undefined,404);await binary(download,'GET',undefined,404);
 const original=await binary(`servicios/${download}`,'GET',preparer,200);ensure(bytes.equals(original),'IMAGEN_PRIVADA_BYTES');
 await call(`servicios/${path}/publicar`,'POST',preparer,{revision:2,confirmado:true},403);
 await call(`servicios/${path}/publicar`,'POST',director,{revision:2,confirmado:true},201);
 try{
 await record('publicada',{id});
 const detail=await call(path);ensure(detail.adjuntos?.some(a=>a.id===archivo&&a.mime==='image/png'&&a.nombre===name&&a.tamano===String(bytes.length)),'IMAGEN_METADATOS');
 const list=await call('publicaciones?tipo=COMUNICADO');ensure(list.some(p=>p.id===id&&p.portada?.id===archivo),'PORTADA_PUBLICA');
 const pub=await binary(download,'GET',undefined,200);ensure(bytes.equals(pub),'IMAGEN_PUBLICA_BYTES');
 }finally{
  // Once publication is confirmed, withdraw this exact fixture even if a read assertion fails.
  await call(`servicios/${path}/retirar`,'POST',director,{revision:2,confirmado:true},201);
  await record('retirada',{id});
 }
 await call(path,'GET',undefined,undefined,404);await binary(download,'GET',undefined,404);
 console.log(`Publicacion B29 ${id}: portada PNG, bytes privados/publicos, permiso de publicacion y retiro OK.`);
}
// The caller has already checked both live DB identities, exact acceptance paths and disabled channels.
export async function runFlows({call,binary,profile,credentials,periods,directorCredentials}){
 const run=randomUUID(),journal=join(profile,`flujos-beta29-${run}.jsonl`),sessions=new Set();
 const handle=await open(journal,'wx',0o600);await handle.close();
 const record=async(kind,data={})=>appendFile(journal,JSON.stringify({kind,fecha:new Date().toISOString(),...data})+'\n',{encoding:'utf8',mode:0o600});
 await record('inicio',{run,puerto:5433});console.log(`Evidencia B29: flujos-beta29-${run}.jsonl`);
 const login=async c=>{const r=await call('cuenta/sesion','POST',undefined,c);ensure(typeof r?.token==='string'&&r.token.length>0,'SESION_NO_EMITIDA');sessions.add(r.token);return r;};
 const logout=async(t,revoked=false)=>{if(revoked){try{await call('cuenta/salir','POST',t);}catch(e){if(e.code!=='HTTP_401_ESPERADO_200')throw e;}}else await call('cuenta/salir','POST',t);sessions.delete(t);};
 let step='perfiles';
 try{
  const d=await login(directorCredentials),r=await login(credentials.find(c=>c.correo==='b24-personal-3@example.invalid')),o=await login(credentials.find(c=>c.correo==='b24-personal-1@example.invalid')),p=await login(credentials.find(c=>c.correo==='b24-personal-5@example.invalid'));
  const all=['SOL_CASOS_CONSULTAR_BETA','SOL_CASOS_REGISTRAR_BETA','SOL_CASOS_DOCUMENTOS_BETA','SOL_TRAMITES_CONSULTAR_BETA','SOL_TRAMITES_REGISTRAR_BETA','SOL_TRAMITES_DOCUMENTOS_BETA','AVISOS_PROPIOS_BETA'];
  assertFixtureProfile(d.perfil,directorCredentials.correo.trim().toLowerCase(),[...all,'SOL_CASOS_RESOLVER_BETA','SOL_TRAMITES_RESOLVER_BETA','CU01_ADMINISTRAR_CUENTAS_BETA','PUBLICACIONES_AUTORIZAR_BETA','PUBLICACIONES_CONSULTAR_BETA'],true);
  assertFixtureProfile(r.perfil,'b24-personal-3@example.invalid',all);assertFixtureProfile(o.perfil,'b24-personal-1@example.invalid',['AVISOS_PROPIOS_BETA']);assertFixtureProfile(p.perfil,'b24-personal-5@example.invalid',['PUBLICACIONES_CONSULTAR_BETA','PUBLICACIONES_PREPARAR_BETA']);
  ensure(!o.perfil.permisos.some(x=>x.startsWith('SOL_'))&&!r.perfil.permisos.some(x=>x.includes('_RESOLVER_'))&&!p.perfil.permisos.includes('PUBLICACIONES_AUTORIZAR_BETA'),'PERMISOS_FIXTURE_CAMBIADOS');
  const common={call,director:d.token,directorId:d.perfil.id,outsider:o.token,run,record};
  step='invitacion';await checkInvitation({...common,mailbox:join(profile,'.di-beta-mail'),login,logout});
  step='solicitudes';for(const [kind,tipo,resultado] of [['especial','CASO_ESPECIAL','ACEPTADO'],['especial','CASO_ESPECIAL','RECHAZADO'],['tramite','EXENCION','ACEPTADO'],['tramite','CAMBIO_CARRERA','RECHAZADO']])await checkSolicitud({...common,registrar:r.token,period:periods[2].id,kind,tipo,resultado});
  step='publicacion';await checkPublication({...common,binary,preparer:p.token});
  step='cierre_sesiones';for(const t of [...sessions])await logout(t);
  await record('superado');console.log('FLUJOS B29 OK: 1 cuenta, 4 solicitudes y decisiones, 8 avisos propios, 1 imagen publicada y retirada.');
 }catch(e){await record('interrumpido',{step,code:typeof e?.code==='string'&&/^[A-Z0-9_]{1,60}$/.test(e.code)?e.code:'FALLO'});console.error(`Flujo B29 interrumpido: ${step}. Consulte la evidencia local antes de repetir.`);throw e;}
 finally{for(const t of [...sessions])try{await logout(t,true);}catch{process.exitCode=1;}}
}
