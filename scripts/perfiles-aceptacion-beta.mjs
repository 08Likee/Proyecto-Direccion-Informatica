// Writes one synthetic profile, two CV originals and one physical reference in the guarded acceptance cluster.
import {randomUUID} from 'node:crypto';
import {fixturePdf} from './datos-aceptacion-beta.mjs';
const check=(ok,code)=>{if(!ok)throw Object.assign(Error('Comprobación CU13 fallida'),{code});};
const required=['CU13_CONSULTAR_PERFILES_BETA','CU13_REGISTRAR_PERFILES_BETA','CU13_MODIFICAR_PERFILES_BETA','CU13_DOCUMENTOS_PERFILES_BETA'];
export async function runProfiles({call,binary,credentials,directorCredentials}){
 await call('profesionales','GET',undefined,undefined,401);
 let director,outsider,id;
 try{
  const signed=await call('cuenta/sesion','POST',undefined,directorCredentials);director=signed.token;
  check(signed.perfil.roles.includes('DIRECTOR')&&required.every(p=>signed.perfil.permisos.includes(p)),'PERFILES_PERMISOS');
  for(const credential of credentials){const s=await call('cuenta/sesion','POST',undefined,credential);if(!required.some(p=>s.perfil.permisos.includes(p))){outsider=s.token;break;}await call('cuenta/salir','POST',s.token);}
  if(outsider)await call('profesionales','GET',outsider,undefined,403);
  else console.log('No hay cuenta B24 sin permisos CU13; la denegación por permisos requiere prueba con otro rol.');
  const tag='C2A01-'+randomUUID(),fecha=new Intl.DateTimeFormat('en-CA',{timeZone:'America/La_Paz',year:'numeric',month:'2-digit',day:'2-digit'}).format(new Date());
  const data={nombre:'Profesional Ficticio '+tag.replace(/[^a-f0-9]/gi,'').replace(/[0-9]/g,n=>String.fromCharCode(97+Number(n))),registro:tag,cedula:null,correo:tag.toLowerCase()+'@example.invalid',telefono:null,especialidad:'Prueba de bases de datos',fecha};
  const review=async(datos,excluir=null)=>{const r=await call('profesionales/coincidencias','POST',director,{datos,excluir},201);check(!r.limitado,'PERFILES_COINCIDENCIAS');return {sello:r.sello,motivo:r.coincidencias.length?'Coincidencia de nombre ficticio revisada; registro de prueba distinto':null,reutilizar:null};};
  const r=await review(data),payload={datos:data,revision:r,confirmado:true,respaldo:null,funcion:'CV'};
  const original=fixturePdf('CU13 - CV FICTICIO',[tag,'Documento exclusivo de prueba, sin validez institucional.']);
  const headers={'x-beta-nombre':encodeURIComponent(tag+'-CV1.pdf'),'x-beta-confirmado':'true','x-beta-datos':encodeURIComponent(JSON.stringify(payload))};
  await binary('profesionales/alta-digital','POST',director,400,{headers,bytes:Buffer.from('Original inválido')});
  const result=await binary('profesionales/alta-digital','POST',director,201,{headers,bytes:original});id=result.id;check(typeof id==='string'&&/^\d+$/.test(id),'PERFILES_ID');console.log('Perfil ficticio creado: '+id);
  const path='profesionales/'+id;
  if(outsider){await call(path,'GET',outsider,undefined,403);await call(path+'/archivos','GET',outsider,undefined,403);}
  const initial=await call(path,'GET',director);check(initial.perfil.registro===tag&&initial.perfil.estado==='VIGENTE','PERFILES_ALTA');
  const listed=await call('profesionales?q='+encodeURIComponent(tag),'GET',director);check(listed.perfiles.some(p=>p.id===id),'PERFILES_BUSQUEDA');
  const a=await call(path+'/archivos','GET',director);check(a.archivos.length===1&&a.archivos[0].version===1&&a.archivos[0].funcion==='CV','PERFILES_CV1');const cv1=a.archivos[0].id;
  const bytes=await binary(path+'/archivos/'+cv1,'GET',director,200);check(bytes.equals(original),'PERFILES_HASH');
  if(outsider)await binary(path+'/archivos/'+cv1,'GET',outsider,403);
  await binary('profesionales/alta-digital','POST',director,409,{headers,bytes:original});
  const next=fixturePdf('CU13 - CV FICTICIO V2',[tag,'Segunda version de prueba.']);
  const cv2=await binary(path+'/archivos','POST',director,201,{headers:{'x-beta-nombre':encodeURIComponent(tag+'-CV2.pdf'),'x-beta-confirmado':'true','x-beta-funcion':'CV'},bytes:next});
  const physical=await call(path+'/archivos/fisico','POST',director,{respaldo:{nombre:tag+' carta ficticia',referencia:'Expediente ficticio '+tag,funcion:'CARTA'},confirmado:true},201);
  const docs=await call(path+'/archivos','GET',director);check(docs.archivos.length===3&&docs.archivos.some(x=>x.id===cv1&&x.version===1)&&docs.archivos.some(x=>x.id===cv2.id&&x.version===2)&&docs.archivos.some(x=>x.id===physical.id&&x.version===null&&x.soporte==='FISICO'),'PERFILES_VERSIONES');
  check((await binary(path+'/archivos/'+cv1,'GET',director,200)).equals(original),'PERFILES_ORIGINAL');
  const corrected={...data,especialidad:'Prueba de seguridad informática'};const correction={datos:corrected,revision:await review(corrected,id),version:initial.version,motivo:'Rectificación ficticia de prueba',confirmado:true};
  await call(path+'/rectificar','POST',director,{...correction,version:'0'.repeat(64)},409);
  await call(path+'/rectificar','POST',director,correction,201);const updated=await call(path,'GET',director);check(updated.perfil.especialidad===corrected.especialidad,'PERFILES_RECTIFICACION');
  await call(path+'/archivar','POST',director,{version:updated.version,motivo:'Cierre de prueba sin validez institucional',confirmado:true},201);const archived=await call(path,'GET',director);check(archived.perfil.estado==='ARCHIVADO','PERFILES_ARCHIVO');
  await call(path+'/archivos/fisico','POST',director,{respaldo:{nombre:'No debe crearse',referencia:tag,funcion:'CV'},confirmado:true},409);
  check((await call(path+'/archivos','GET',director)).archivos.length===3,'PERFILES_CONSERVACION');
  check((await binary(path+'/archivos/'+cv1,'GET',director,200)).equals(original),'PERFILES_ARCHIVO_ORIGINAL');
  const audit=await call('cuenta/auditoria?modulo=M02&recurso=PERFIL_PROFESIONAL&accion=ARCHIVAR_PERFIL','GET',director);check(audit.eventos.some(x=>x.accion==='ARCHIVAR_PERFIL'&&x.recurso==='PERFIL_PROFESIONAL'),'PERFILES_AUDITORIA');
  console.log('PERFILES C2 A01 OK: alta, coincidencias, búsqueda, dos CV, respaldo físico, descarga, rectificación, archivo y auditoría. Perfil ficticio archivado: '+id);
 }finally{try{if(outsider)await call('cuenta/salir','POST',outsider);}finally{if(director)await call('cuenta/salir','POST',director);}}
}
