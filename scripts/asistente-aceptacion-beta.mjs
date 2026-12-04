// Only the guarded acceptance runner: synthetic conversations, no provider or business writes.
import {randomUUID} from 'node:crypto';
const permission='CU31_USAR_ASISTENTE_BETA';
const check=(ok,code)=>{if(!ok)throw Object.assign(Error('Comprobación C2 A08 fallida'),{code});};
export async function runAssistant({call,credentials,directorCredentials,security}){
 const base='asistente/conversaciones';let token;const others=[];
 await call('asistente/catalogo','GET',undefined,undefined,401);
 try{
  const auth=await call('cuenta/sesion','POST',undefined,directorCredentials);token=auth.token;check(auth.perfil.roles.includes('DIRECTOR')&&auth.perfil.permisos.includes(permission),'A08_DIRECTOR');
  const catalog=await call('asistente/catalogo','GET',token);check(catalog.generalLocal===false&&catalog.ambitos.length===12&&!catalog.adjuntos&&!catalog.voz&&!catalog.operaciones,'A08_CATALOGO');
  const before=(await security.query('SELECT count(*)::text n FROM administrativo.trabajo_investigacion')).rows[0].n;
  const chat=await call(base,'POST',token,{},201);check(chat.version===0&&typeof chat.id==='string','A08_CREAR');
  const path=base+'/'+chat.id,send=(body,expected=201)=>call(path+'/mensajes','POST',token,body,expected);
  const b=(modo,texto,version,more={})=>({modo,texto,version,idioma:'es',confirmar:true,...more});
  await send(b('GENERAL','Ficticio',0,{filtros:{ambito:'investigacion',q:'C2A05-FICTICIO'}}),400);
  await send({...b('GENERAL','Ficticio',0),confirmar:false},400);
  const g=await send(b('GENERAL','C2A08 FICTICIO: ¿qué es una variable?',0,{consentimientoLocal:true}));check(g.version===2&&g.mensajes.length===2&&g.mensajes[1].emisor==='SISTEMA'&&g.mensajes[1].modelo===null&&g.mensajes[1].fuentes.length===0,'A08_GENERAL_SIN_MODELO');
  await send(b('GENERAL','Repetición ficticia',0),409);
  const inst=await send(b('INSTITUCIONAL','C2A08 FICTICIO: consultar investigación',2,{filtros:{ambito:'investigacion',q:'C2A05-FICTICIO',gestion:'2024',fechaBase:'REALIZACION'}}));
  const m=inst.mensajes[1],f=m.fuentes.find(x=>x.titulo.includes('C2A05-FICTICIO'));check(inst.version===4&&m.emisor==='SISTEMA'&&f&&m.fuentes.every(x=>x.ambito==='investigacion'&&!Object.hasOwn(x,'archivo')&&!Object.hasOwn(x,'detalle')),'A08_FUENTES');
  const src=path+'/mensajes/'+m.id+'/fuentes/';const opened=await call(src+'investigacion/'+f.id,'GET',token);check(opened.fuente.id===f.id&&opened.fuente.titulo===f.titulo,'A08_ABRIR');
  await call(src+'titulacion/'+f.id,'GET',token,undefined,404);await call(path+'/mensajes/'+g.mensajes[0].id+'/fuentes/investigacion/'+f.id,'GET',token,undefined,404);
  const none=await send(b('INSTITUCIONAL','C2A08 FICTICIO: sin coincidencias',4,{filtros:{ambito:'investigacion',q:'C2A08SINCOINCIDENCIA'+randomUUID().replaceAll('-','')}}));check(none.version===6&&none.mensajes[1].fuentes.length===0,'A08_SIN_EVIDENCIA');
  const op=await send(b('OPERACION','C2A08 FICTICIO: crear una investigación',6));check(op.version===8&&op.mensajes[1].texto.includes('CU-32')&&op.mensajes[1].fuentes.length===0,'A08_SOLO_LECTURA');
  const g2=await send(b('GENERAL','C2A08 FICTICIO: pregunta independiente',8));check(g2.version===10&&g2.mensajes.length===2&&g2.mensajes[1].fuentes.length===0,'A08_AISLAMIENTO_GENERAL');
  const history=await call(path,'GET',token);check(history.conversacion.version===10&&history.mensajes.length===10&&history.mensajes.every(x=>!x.oculto)&&history.mensajes.find(x=>x.id===m.id).fuentes.some(x=>x.id===f.id),'A08_HISTORIAL');
  const links=(await security.query(`SELECT f.tipo_fuente tipo,count(*)::int n FROM asistencia.fuente_mensaje f JOIN asistencia.mensaje_conversacion m USING(id_mensaje) WHERE m.id_conversacion=$1::bigint GROUP BY f.tipo_fuente`,[chat.id])).rows;
  check(links.find(x=>x.tipo==='CONSULTA')?.n===2&&links.find(x=>x.tipo==='REGISTRO')?.n===m.fuentes.length&&links.length===2,'A08_PROCEDENCIA');
  let denied=false,foreign=null;
  for(const c of credentials){const other=await call('cuenta/sesion','POST',undefined,c);others.push(other.token);if(other.perfil.permisos.includes(permission)){await call(path,'GET',other.token,undefined,404);foreign=(await call(base,'POST',other.token,{},201)).id;}else{await call('asistente/catalogo','GET',other.token,undefined,403);await call(path,'GET',other.token,undefined,403);denied=true;
    // A synthetic empty foreign conversation verifies Director cannot bypass ownership even when the fictitious owner has no assistant permission.
    if(!foreign){check(/^b24-personal-[1-6]@example\.invalid$/.test(c.correo)&&typeof other.perfil.id==='string','A08_FICTICIO');const r=await security.query(`INSERT INTO asistencia.conversacion(titulo_conversacion,fecha_creacion,id_cuenta) SELECT 'C2A08 FICTICIO - prueba titularidad',clock_timestamp(),id_cuenta FROM seguridad.cuenta_personal WHERE id_cuenta=$1::bigint AND lower(btrim(correo_institucional))=$2::text AND estado_cuenta='ACTIVA' RETURNING id_conversacion::text id`,[other.perfil.id,c.correo]);check(r.rowCount===1,'A08_FIXTURE');foreign=r.rows[0].id;}}
   if(denied&&foreign)break;
  }
  check(denied&&foreign,'A08_CUENTAS');await call(base+'/'+foreign,'GET',token,undefined,404);await call(base+'/'+foreign+'/mensajes','POST',token,b('GENERAL','No debe persistir',0),404);
  const list=await call(base,'GET',token);check(list.conversaciones.some(x=>x.id===chat.id)&&!list.conversaciones.some(x=>x.id===foreign),'A08_LISTADO_PROPIO');
  const after=(await security.query('SELECT count(*)::text n FROM administrativo.trabajo_investigacion')).rows[0].n;check(before===after,'A08_NO_ESCRITURA');
  const audit=await call('cuenta/auditoria?modulo=M05&accion=ABRIR_FUENTE_ASISTENTE','GET',token);check(audit.eventos.some(e=>e.accion==='ABRIR_FUENTE_ASISTENTE')&&audit.eventos.every(e=>!Object.hasOwn(e,'datos_nuevos')&&!Object.hasOwn(e,'contenido_mensaje')),'A08_AUDITORIA');
  console.log(`ASISTENTE C2 A08 OK: conversación ficticia ${chat.id}, historial, modo general sin proveedor, fuentes institucionales, titularidad, permisos, solo lectura y auditoría comprobados.`);
 }finally{for(const t of [token,...others].filter(Boolean))await call('cuenta/salir','POST',t).catch(()=>{});}
}
