// C2/A10 + R07: repeatable regression of existing synthetic evidence. No business writes.
import { runSearch } from './busqueda-aceptacion-beta.mjs';
import { analysisXlsx,researchDocx } from './importacion-fixtures.mjs';
import { fixturePdf } from './datos-aceptacion-beta.mjs';
const ensure=(ok,code)=>{if(!ok)throw Object.assign(Error('Comprobación de estabilización fallida'),{code});};
const id=v=>typeof v==='string'&&/^[1-9]\d{0,18}$/.test(v)&&BigInt(v)<=9223372036854775807n;
const ASSIST='CU31_USAR_ASISTENTE_BETA';
const CONDITIONS_VERSION='beta-r061b-1';
export function acceptedConditions(r){
 ensure(r?.version===CONDITIONS_VERSION && (r.aceptacion===null || (id(r.aceptacion?.id)&&r.aceptacion.version===r.version&&typeof r.aceptacion.audio==='boolean'&&typeof r.aceptacion.fecha==='string'&&Number.isFinite(Date.parse(r.aceptacion.fecha)))),'R07_CONDICIONES_CONTRATO');
 return r.aceptacion!==null;
}
export function crossOwnerStatus(permissions,conditions){return permissions.includes(ASSIST)&&acceptedConditions(conditions)?404:403;}
const IMPORT=['CU30_IMPORTAR_INFORMACION_BETA','CU17_CONSULTAR_INVESTIGACION_BETA','CU17_GESTIONAR_INVESTIGACION_BETA','CU17_DOCUMENTOS_INVESTIGACION_BETA'];
export function inventoryGate(r){return r?.soloLectura===true&&r.inventarioCompleto===true&&Number.isSafeInteger(r.referencias)&&r.referencias>0&&r.verificadas===r.referencias&&['faltantes','inconsistentes','metadatosInvalidos','externas','entradasNoReconocidas'].every(k=>r[k]===0)&&Array.isArray(r.incidencias)&&r.incidencias.length===0&&Number.isInteger(r.sinReferencia)&&r.sinReferencia>=0&&r.sinReferencia<=2;}
export function readOnlyCalls(call,binary,onLogin=()=>{}){
 const get=async(path,method='GET',token,body,expected=200)=>{ensure(method==='GET'&&body===undefined||method==='POST'&&['cuenta/sesion','cuenta/salir'].includes(path),'A10_ESCRITURA_BLOQUEADA');const result=await call(path,method,token,body,expected);if(method==='POST'&&path==='cuenta/sesion'&&typeof result?.token==='string')onLogin(result.token);return result;};
 const download=async(path,method,token,expected,upload)=>{ensure(method==='GET'&&upload===undefined,'A10_TRANSFERENCIA_BLOQUEADA');return binary(path,method,token,expected);};
 return {call:get,binary:download};
}
// No arbitrary conversation scan: select only the exact A09 fixture filename and owner, via source linkage.
export async function fixtureConversation(security,actor){
 ensure(id(actor),'A10_ACTOR');const {rows}=await security.query(`SELECT DISTINCT v.id_conversacion::text id FROM asistencia.conversacion v JOIN asistencia.mensaje_conversacion m USING(id_conversacion) JOIN asistencia.fuente_mensaje f USING(id_mensaje) JOIN administrativo.archivo_documental a ON a.id_archivo=f.id_archivo WHERE v.id_cuenta=$1::bigint AND a.nombre_original='C2A09-ficticio.xlsx' AND a.procedencia_archivo='CONVERSACIONAL' ORDER BY 1 LIMIT 26`,[actor]);
 ensure(rows.length>0&&rows.length<=25&&rows.every(x=>id(x.id)),'A10_FIXTURE_A09');return rows.map(x=>x.id);
}
export async function runStabilization({call,binary,security,credentials,directorCredentials,inventory,report,search=runSearch}){
 const sessions=new Set();const safe=readOnlyCalls(call,binary,t=>sessions.add(t));call=safe.call;binary=safe.binary;
 const before=await inventory();ensure(inventoryGate(before),'A10_INVENTARIO_INICIAL');
 let checked=0,closed=0,denied=0,documents=0,imports=0,deniedPermission=0,deniedConditions=0,deniedOwnership=0;let completed=false;
 const login=async c=>{const a=await call('cuenta/sesion','POST',undefined,c);ensure(typeof a?.token==='string'&&a.token.length>0,'A10_SESION');ensure(id(a.perfil?.id)&&Array.isArray(a.perfil.permisos)&&Array.isArray(a.perfil.roles),'A10_PERFIL');return a;};
 const get=(p,t,e=200)=>call(p,'GET',t,undefined,e);
 try{
  await search({call,binary,credentials,directorCredentials});
  const a=await login(directorCredentials),t=a.token;ensure(a.perfil.roles.includes('DIRECTOR')&&a.perfil.permisos.includes(ASSIST)&&IMPORT.every(p=>a.perfil.permisos.includes(p)),'A10_DIRECTOR');
  ensure(acceptedConditions(await get('asistente/condiciones',t)),'R07_DIRECTOR_CONDICIONES_NO_VIGENTES');
  const ac=await get('asistente/catalogo',t),ic=await get('importaciones/catalogo',t);ensure(ac.generalLocal===false&&ac.generalGroq===false&&ac.vozGroq===false&&ac.adjuntos===false&&ac.operaciones===false&&ac.consultaNatural===true&&Array.isArray(ac.ambitos)&&ac.ambitos.length===12&&new Set(ac.ambitos.map(x=>x.id)).size===12&&!ic.habilitado&&!ic.ocr&&!ic.ia,'A10_OPT_IN');
  const list=await get('importaciones',t);ensure(Array.isArray(list.tareas),'A10_TAREAS');
  for(const [name,state,op] of [['c2a07-ficticio.xlsx','FINALIZADA','CREAR'],['c2a07-ficticio.docx','FINALIZADA','CORREGIR'],['c2a07-ficticio.pdf','CANCELADA',null]]){
   const task=list.tareas.find(x=>x.nombre===name&&x.estado===state);ensure(task&&id(task.id),'A10_FIXTURE_A07');const d=await get('importaciones/'+task.id,t);ensure(d.tarea?.estado===state&&!d.confirmable&&Array.isArray(d.resultados)&&(op?d.resultados.length===1&&d.resultados[0].operacion===op:d.resultados.length===0),'A10_RESULTADO_A07');const b=await binary('importaciones/'+task.id+'/fuente','GET',t,200);ensure(Buffer.isBuffer(b)&&b.length>4&&b.subarray(0,op?2:5).toString()===(op?'PK':'%PDF-'),'A10_ORIGINAL_A07');imports++;
  }
  let history;for(const chat of await fixtureConversation(security,a.perfil.id)){const h=await get('asistente/conversaciones/'+chat,t);if(h.mensajes?.filter(m=>m.documento?.nombre?.startsWith('C2A09-ficticio.')).length===3){history=h;break;}}
  ensure(history&&id(history.conversacion?.id),'A10_HISTORIAL_A09');const path='asistente/conversaciones/'+history.conversacion.id;let originalPath;
  for(const [ext,expected] of [['xlsx',analysisXlsx()],['docx',researchDocx([['C2A09 texto Word ficticio']])],['pdf',fixturePdf('C2A09 PDF FICTICIO',['Referencia documental ficticia'])]]){const m=history.mensajes.find(x=>x.documento?.nombre==='C2A09-ficticio.'+ext);ensure(m&&!m.oculto&&id(m.id)&&id(m.documento.id),'A10_DOCUMENTO_A09');const p=path+'/mensajes/'+m.id+'/documento/'+m.documento.id;const b=await binary(p,'GET',t,200);ensure(Buffer.isBuffer(b)&&b.equals(expected),'A10_ORIGINAL_A09');if(ext==='xlsx'){ensure(typeof m.texto==='string'&&m.texto.includes('suma: 0.15;')&&m.texto.includes('promedio: 0.0375')&&m.texto.includes('Estudiante Ficticio'),'A10_CALCULO_A09');originalPath=p;}documents++;}
  for(const p of ['busqueda/catalogo','importaciones/catalogo','asistente/catalogo','asistente/condiciones']){await get(p,undefined,401);denied++;}
  for(const c of credentials){const other=await login(c),p=other.perfil.permisos;ensure(other.perfil.id!==a.perfil.id,'A10_TITULAR');let conditions=null;if(p.includes(ASSIST)){conditions=await get('asistente/condiciones',other.token);if(!acceptedConditions(conditions)){await get('asistente/catalogo',other.token,403);denied++;deniedConditions++;}else deniedOwnership++;}else{await get('asistente/condiciones',other.token,403);denied++;deniedPermission++;}
   const st=crossOwnerStatus(p,conditions);await get(path,other.token,st);await binary(originalPath,'GET',other.token,st);denied+=2;
   if(!IMPORT.every(k=>p.includes(k))){await get('importaciones/catalogo',other.token,403);denied++;}
   if(!p.includes('CU24_BUSCAR_INFORMACION_BETA')){await get('busqueda/catalogo',other.token,403);denied++;}checked++;
  }
  completed=true;
 }finally{
  for(const t of sessions)try{try{await get('cuenta/perfil',t,401);}catch{await call('cuenta/salir','POST',t);await get('cuenta/perfil',t,401);}closed++;}catch{}
  const after=await inventory();const stable=inventoryGate(after)&&before.referencias===after.referencias&&before.sinReferencia===after.sinReferencia;
  await report({fechaUtc:new Date().toISOString(),alcance:'C2 R07: API local: lecturas, sesiones y auditoría; no altas de negocio ni proveedor externo',completado:completed&&stable&&closed===sessions.size,denegacionesPorCuenta:{sinCU31:deniedPermission,sinCondiciones:deniedConditions,titularidadConCondiciones:deniedOwnership},cuentasB24:checked,sesionesCreadas:sessions.size,sesionesCerradas:closed,denegaciones:denied,originalesConversacionales:documents,tareasImportacion:imports,inventarioAntes:before,inventarioDespues:after,inventarioEstable:stable,archivosSinReferenciaConservados:after.sinReferencia});
  ensure(stable,'A10_INVENTARIO_FINAL');ensure(closed===sessions.size,'A10_CIERRE');
 }
 ensure(completed&&checked===6&&documents===3&&imports===3,'A10_INCOMPLETO');console.log('ESTABILIZACION C2 A10 OK: búsqueda, importaciones, originales privados, titularidad, sesiones e inventario; sin nuevas altas de negocio.');console.log('ESTABILIZACION C2 R07 OK: condiciones vigentes comprobadas, proveedores externos desactivados y denegaciones clasificadas.');
}
