// Only invoked by the guarded 5433 launcher. Synthetic records remain as evidence.
import {randomUUID} from 'node:crypto';
import {fixturePdf} from './datos-aceptacion-beta.mjs';
const check=(ok,code)=>{if(!ok)throw Object.assign(Error('Comprobación C2 A02 fallida'),{code});};
const permissions=['CU11_CONSULTAR_DOCENTES_BETA','CU11_REGISTRAR_DOCENTES_BETA','CU11_CORREGIR_DOCENTES_BETA','CU11_DOCUMENTOS_DOCENTES_BETA','CU12_RESOLVER_DOCENTES_BETA','CU13_INVITACIONES_BETA','CU13_CONSULTAR_PERFILES_BETA','CU13_REGISTRAR_PERFILES_BETA','CU13_DOCUMENTOS_PERFILES_BETA','AVISOS_PROPIOS_BETA'];
const sleep=ms=>new Promise(r=>setTimeout(r,ms));
export async function runFaculty({call,binary,credentials,directorCredentials,periods}){
 await call('docentes','GET',undefined,undefined,401);let token,outsider;const tag='C2A02-'+randomUUID(),fecha=new Intl.DateTimeFormat('en-CA',{timeZone:'America/La_Paz',year:'numeric',month:'2-digit',day:'2-digit'}).format(new Date());
 const name='Profesional Ficticio '+tag.replace(/[^a-f0-9]/gi,'').replace(/[0-9]/g,n=>String.fromCharCode(97+Number(n)));
 try{
  const auth=await call('cuenta/sesion','POST',undefined,directorCredentials);token=auth.token;check(auth.perfil.roles.includes('DIRECTOR')&&permissions.every(x=>auth.perfil.permisos.includes(x)),'DOCENTES_PERMISOS');
  for(const cred of credentials){const auth=await call('cuenta/sesion','POST',undefined,cred);if(!auth.perfil.permisos.includes(permissions[0])){outsider=auth.token;break;}await call('cuenta/salir','POST',auth.token);}
  if(outsider)await call('docentes','GET',outsider,undefined,403);
  else console.log('No hay cuenta B24 sin permiso de consulta docente; denegación real por rol pendiente.');
  const period=periods.find(p=>p.tipo==='SEMESTRE_REGULAR');check(period,'DOCENTES_PERIODO');
  const p={nombre:name,registro:tag,cedula:null,correo:tag.toLowerCase()+'@example.invalid',telefono:null,especialidad:'Prueba sintética de ingeniería',fecha};
  const match=await call('profesionales/coincidencias','POST',token,{datos:p,excluir:null},201);check(!match.limitado,'DOCENTES_COINCIDENCIAS_PERFIL');
  const profilePayload={datos:p,revision:{sello:match.sello,motivo:match.coincidencias.length?'Coincidencia ficticia revisada':null,reutilizar:null},confirmado:true,respaldo:null,funcion:'CV'};
  const pdf=fixturePdf('CU13 - CV FICTICIO C2A02',[tag,'Sin validez institucional']);
  const profile=await binary('profesionales/alta-digital','POST',token,201,{headers:{'x-beta-nombre':encodeURIComponent(tag+'-cv.pdf'),'x-beta-datos':encodeURIComponent(JSON.stringify(profilePayload)),'x-beta-confirmado':'true'},bytes:pdf});
  const cv=(await call('profesionales/'+profile.id+'/archivos','GET',token)).archivos.find(x=>x.funcion==='CV');check(cv?.version===1,'DOCENTES_CV');
  const makeReview=async(datos,identidadNueva=null,excluir=null)=>{const r=await call('docentes/coincidencias','POST',token,{datos,identidadNueva,excluir},201);check(!r.limitado&&!r.identidades.some(x=>x.identidad),'DOCENTES_COINCIDENCIAS');return {sello:r.sello,motivo:r.registros.length||r.identidades.length?'Coincidencia ficticia revisada':null};};
  const base={naturaleza:'SOLICITUD_INDIVIDUAL',tipo:'SUPLENCIA',nombre:name,cobertura:null,fecha,modalidad:'PRESENCIAL',periodo:period.id,profesional:profile.id};
  async function create(datos,ref,raw=false){const payload={datos,identidadNueva:null,revision:await makeReview(datos),confirmado:true,respaldo:raw?null:{nombre:tag+' carta '+ref,referencia:'Expediente ficticio '+tag+' '+ref,funcion:'CARTA'},funcion:raw?'CARTA':null};if(raw)return binary('docentes/alta-digital','POST',token,201,{headers:{'x-beta-nombre':encodeURIComponent(tag+'-carta.pdf'),'x-beta-datos':encodeURIComponent(JSON.stringify(payload)),'x-beta-confirmado':'true'},bytes:pdf});return call('docentes','POST',token,payload,201);}
  const a=await create(base,'aceptacion',true);check(a.estado==='PENDIENTE','DOCENTES_PENDIENTE');const path='docentes/'+a.id;
  if(outsider){await call(path,'GET',outsider,undefined,403);await call(path+'/archivos','GET',outsider,undefined,403);}
  const original=(await call(path+'/archivos','GET',token)).archivos[0];check((await binary(path+'/archivos/'+original.id,'GET',token,200)).equals(pdf),'DOCENTES_ORIGINAL');
  await binary(path+'/archivos/'+cv.id,'GET',token,404);
  const d=await call(path,'GET',token);const corrected={...base,modalidad:'VIRTUAL'};
  const rectification={datos:corrected,identidadNueva:null,revision:await makeReview(corrected,null,a.id),version:d.version,motivo:'Corrección ficticia de modalidad',confirmado:true};
  await call(path+'/rectificar','POST',token,{...rectification,version:'0'.repeat(64)},409);await call(path+'/rectificar','POST',token,rectification,201);
  const detail=await call(path,'GET',token);check(detail.registro.modalidad==='VIRTUAL'&&detail.historia.some(x=>x.accion==='CORREGIR_DOCENTE'),'DOCENTES_RECTIFICACION');
  const physical=await call(path+'/archivos/fisico','POST',token,{respaldo:{nombre:'Referencia de prueba',referencia:'Expediente ficticio '+tag,funcion:'RESPALDO'},version:detail.version,confirmado:true},201);
  const reviewed=await call(path,'GET',token);const decision={resultado:'ACEPTADO',fundamento:'Revisión ficticia de prueba, no constituye nombramiento',fecha,respaldo:physical.id,version:reviewed.version,confirmado:true,referenciaRequisitos:'Normativa exclusivamente ficticia de aceptación'};
  if(outsider)await call(path+'/decision','POST',outsider,decision,403);
  await call(path+'/decision','POST',token,{...decision,version:detail.version},409);await call(path+'/decision','POST',token,{...decision,referenciaRequisitos:null},400);await call(path+'/decision','POST',token,decision,201);await call(path+'/decision','POST',token,decision,409);
  check((await call(path,'GET',token)).registro.estado==='ACEPTADO','DOCENTES_ACEPTACION');check((await call(path+'/archivos','GET',token)).archivos.some(x=>x.id===physical.id&&x.sustento),'DOCENTES_SUSTENTO');
  const r=await create({...base,tipo:'ANIO_SABATICO'},'rechazo');const rd=await call('docentes/'+r.id,'GET',token),rDoc=(await call('docentes/'+r.id+'/archivos','GET',token)).archivos[0];
  await call('docentes/'+r.id+'/decision','POST',token,{...decision,resultado:'RECHAZADO',respaldo:rDoc.id,version:rd.version,referenciaRequisitos:null},201);check((await call('docentes/'+r.id,'GET',token)).registro.estado==='RECHAZADO','DOCENTES_RECHAZO');
  const c=await create({...base,naturaleza:'COBERTURA',tipo:'INTERINATO',nombre:null,profesional:null,modalidad:'AMBAS',cobertura:'Necesidad ficticia '+tag},'cobertura');const cp='docentes/'+c.id;check(c.estado==='SIN_DECISION_INDIVIDUAL','DOCENTES_COBERTURA');const cd=await call(cp,'GET',token);const cDoc=(await call(cp+'/archivos','GET',token)).archivos[0];
  await call(cp+'/decision','POST',token,{...decision,version:cd.version,respaldo:cDoc.id},409);
  await call(cp+'/candidatos','POST',token,{perfil:profile.id,confirmado:true},201);check((await call(cp+'/candidatos','GET',token)).candidatos.some(x=>x.id===profile.id),'DOCENTES_CANDIDATO');
  const invitation={registro:c.id,perfil:profile.id,cv:cv.id,fecha,contexto:'Invitación realizada ficticia',referencia:'Invitación de prueba '+tag,resultado:null,evidencia:cDoc.id,confirmado:true,motivoCoincidencia:null};
  await call(cp+'/invitaciones','POST',token,{...invitation,cv:cDoc.id},409);const inv=await call(cp+'/invitaciones','POST',token,invitation,201);await call(cp+'/invitaciones','POST',token,invitation,409);
  await call(cp+'/invitaciones/'+inv.id+'/resultado','POST',token,{anterior:null,resultado:'ACEPTADA',motivo:'Resultado ficticio conocido',confirmado:true},201);await call(cp+'/invitaciones/'+inv.id+'/resultado','POST',token,{anterior:null,resultado:'RECHAZADA',motivo:'Estado anterior incorrecto',confirmado:true},409);
  check((await call(cp+'/invitaciones','GET',token)).invitaciones.some(x=>x.id===inv.id&&x.cv===cv.id&&x.version===1&&x.resultado==='ACEPTADA'),'DOCENTES_INVITACION');
  const list=await call('docentes?tipo=SUPLENCIA&estado=ACEPTADO&q='+encodeURIComponent(name),'GET',token);check(list.registros.some(x=>x.id===a.id),'DOCENTES_FILTROS');
  const audit=await call('cuenta/auditoria?modulo=M02&recurso=REGISTRO_DOCENTE&accion=RESOLVER_DOCENTE','GET',token);check(audit.eventos.some(x=>x.accion==='RESOLVER_DOCENTE'),'DOCENTES_AUDITORIA');
  // Wait boundedly for worker, do not claim external delivery.
  let seen=[];for(let attempt=0;attempt<12;attempt++){const notices=await call('servicios/avisos?filtro=todos&pagina=1','GET',token);seen=notices.registros.filter(x=>x.categoria==='docente'&&x.recurso===a.id);if(['REGISTRAR_DOCENTE','CORREGIR_DOCENTE','RESOLVER_DOCENTE'].every(k=>seen.some(x=>x.tipo===k)))break;await sleep(3000);}
  check(['REGISTRAR_DOCENTE','CORREGIR_DOCENTE','RESOLVER_DOCENTE'].every(k=>seen.some(x=>x.tipo===k)),'DOCENTES_AVISOS');
  console.log(`DOCENTES C2 A02 OK: aceptación ${a.id}, rechazo ${r.id}, cobertura ${c.id}, perfil ${profile.id}, invitación ${inv.id}; respaldos, permisos, historial y avisos internos comprobados.`);
 }finally{try{if(outsider)await call('cuenta/salir','POST',outsider);}finally{if(token)await call('cuenta/salir','POST',token);}}
}
