export const READ='CU05_CONSULTAR_CORRESPONDENCIA_BETA';
export const WRITE='CU05_REGISTRAR_CORRESPONDENCIA_BETA';
export const CORRECT='CU05_CORREGIR_CORRESPONDENCIA_BETA';
export const FOLLOW='CU05_SEGUIMIENTO_CORRESPONDENCIA_BETA';
export const TYPES=['CARTA','OFICIO','CIRCULAR','MEMORANDO','OTRO'] as const;
export const DIRECTIONS=['ENTRANTE','SALIENTE'] as const;
export const MODES=['FISICA','DIGITAL'] as const;
export const ACTIONS=['RECEPCION','DESPACHO','RESPUESTA','REITERACION'] as const;
export const SITUATIONS=['INFORMATIVA','PENDIENTE','RESPONDIDA'] as const;
const object=(v:unknown):v is Record<string,unknown>=>!!v&&typeof v==='object'&&!Array.isArray(v);
const exact=(v:Record<string,unknown>,keys:string[])=>Object.keys(v).length===keys.length&&keys.every(k=>Object.hasOwn(v,k));
const text=(v:unknown,max:number):v is string=>typeof v==='string'&&v.trim().length>0&&[...v.trim()].length<=max&&!/\p{Cc}/u.test(v);
const member=(v:unknown,items:readonly string[]):v is string=>typeof v==='string'&&items.includes(v);
export const idValid=(v:unknown):v is string=>typeof v==='string'&&/^[1-9][0-9]{0,18}$/.test(v)&&BigInt(v)<=9223372036854775807n;
export function validDate(v:unknown):v is string {if(typeof v!=='string'||!/^\d{4}-\d{2}-\d{2}$/.test(v)||v.startsWith('0000'))return false;const d=new Date(v+'T00:00:00Z');return Number.isFinite(d.valueOf())&&d.toISOString().slice(0,10)===v;}
export function canCorrespondence(p:{permisos:readonly string[]},operation:string){return [READ,WRITE,FOLLOW,CORRECT].includes(operation)&&p.permisos.includes(READ)&&p.permisos.includes(operation);}
export function parseCreate(v:unknown){if(!object(v)||!exact(v,['sentido','tipo','referencia','asunto','fecha','remitente','destinatario','modalidad','requiereRespuesta','confirmado','coincidencias'])||!member(v.sentido,DIRECTIONS)||!member(v.tipo,TYPES)||!(v.referencia===null||text(v.referencia,100))||!text(v.asunto,500)||!validDate(v.fecha)||!text(v.remitente,300)||!text(v.destinatario,300)||!(v.modalidad===null||member(v.modalidad,MODES))||typeof v.requiereRespuesta!=='boolean'||v.confirmado!==true||!Array.isArray(v.coincidencias)||v.coincidencias.length>100||!v.coincidencias.every(idValid)||new Set(v.coincidencias).size!==v.coincidencias.length)return null;
return {sentido:v.sentido,tipo:v.tipo,referencia:v.referencia===null?null:v.referencia.trim(),asunto:v.asunto.trim(),fecha:v.fecha,remitente:v.remitente.trim(),destinatario:v.destinatario.trim(),modalidad:v.modalidad,requiereRespuesta:v.requiereRespuesta,coincidencias:v.coincidencias as string[]};}
export type Create=NonNullable<ReturnType<typeof parseCreate>>;
export function parseFilters(v:unknown){if(!object(v)||Object.keys(v).some(k=>!['sentido','tipo','desde','hasta','situacion','requiereRespuesta','pagina'].includes(k)))return null;const {sentido,tipo,desde,hasta,situacion,requiereRespuesta}=v;const p=v.pagina??'1';if((sentido!==undefined&&!member(sentido,DIRECTIONS))||(tipo!==undefined&&!member(tipo,TYPES))||(desde!==undefined&&!validDate(desde))||(hasta!==undefined&&!validDate(hasta))||(typeof desde==='string'&&typeof hasta==='string'&&desde>hasta)||(situacion!==undefined&&!member(situacion,SITUATIONS))||(requiereRespuesta!==undefined&&!member(requiereRespuesta,['true','false']))||typeof p!=='string'||!/^\d{1,3}$/.test(p)||+p<1||+p>500)return null;return {sentido:sentido??null,tipo:tipo??null,desde:desde??null,hasta:hasta??null,situacion:situacion??null,requiereRespuesta:requiereRespuesta===undefined?null:requiereRespuesta==='true',pagina:+p};}
export type Filters=NonNullable<ReturnType<typeof parseFilters>>;
export function parseAction(v:unknown){if(!object(v)||!exact(v,['tipo','fecha','observacion','relacionada','confirmado'])||!member(v.tipo,ACTIONS)||!validDate(v.fecha)||!(v.observacion===null||text(v.observacion,1000))||v.confirmado!==true)return null;const relation=v.tipo==='RESPUESTA'||v.tipo==='REITERACION';if(relation?!idValid(v.relacionada):v.relacionada!==null)return null;return {tipo:v.tipo,fecha:v.fecha,observacion:v.observacion===null?null:v.observacion.trim(),relacionada:v.relacionada as string|null};}
export type Action=NonNullable<ReturnType<typeof parseAction>>;
export function sameIds(a:readonly string[],b:readonly string[]){return a.length===b.length&&[...a].sort().every((id,i)=>id===[...b].sort()[i]);}
export function actionAllowed(a:Action,main:{id:string;sentido:string;fecha:string;situacion:string},related?:{id:string;sentido:string;fecha:string}){if(a.fecha<main.fecha)return false;if(a.tipo==='RECEPCION')return main.sentido==='ENTRANTE';if(a.tipo==='DESPACHO')return main.sentido==='SALIENTE';return main.situacion==='PENDIENTE'&&!!related&&related.id!==main.id&&related.fecha>=main.fecha&&a.fecha>=related.fecha&&(a.tipo==='RESPUESTA'?related.sentido!==main.sentido:related.sentido===main.sentido);}

// No modificar sentido, fecha, necesidad de respuesta ni actuaciones mediante correccion.
const editable=['tipo','referencia','asunto','remitente','destinatario','modalidad'] as const;
const snapshotKeys=['sentido','tipo','referencia','asunto','fecha','remitente','destinatario','modalidad','requiereRespuesta','situacion'] as const;
export function parseCorrection(v:unknown){
 if(!object(v)||!exact(v,['anterior','nuevos','motivo','confirmado','coincidencias'])||!object(v.anterior)||!exact(v.anterior,[...snapshotKeys])||!member(v.anterior.situacion,SITUATIONS)||!object(v.nuevos)||!exact(v.nuevos,[...editable])||!text(v.motivo,500)||v.confirmado!==true)return null;
 const {situacion,...previous}=v.anterior;
 const old=parseCreate({...previous,confirmado:true,coincidencias:[]});
 const next=parseCreate({...previous,...v.nuevos,confirmado:true,coincidencias:v.coincidencias});
 if(!old||!next||editable.every(k=>old[k]===next[k]))return null;
 return {anterior:{...previous,situacion},nuevos:next,motivo:v.motivo.trim()};
}
export function correctionCurrent(snapshot:Record<string,unknown>,current:object){const row=current as Record<string,unknown>;return snapshotKeys.every(k=>snapshot[k]===row[k]);}
