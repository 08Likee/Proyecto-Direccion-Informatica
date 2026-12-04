import {createHash} from 'node:crypto';
import type {UnidadExtraida,Celda} from '../../../infrastructure/document-extraction/local-extractor';
import {datosInvestigacion} from '../../pk04-actividades-antecedentes/business/antecedentes.model';
import type {Coincidencia,Investigacion} from '../../pk04-actividades-antecedentes/business/antecedentes.model';
import {exacto,hashValido,idValido,objeto,texto} from '../../pk03-administrativa-docente/business/profesionales.model';
// First supported mapping is deliberately narrow. It is not an enabled destination yet.
export const ESQUEMA_IMPORTACION_INVESTIGACION='INVESTIGACION_V1';
export type MapaInvestigacion={titulo:number;autor:number;realizacion:number|null;publicacion:number|null;descripcion:number|null};
export type VistaExtraida={original:UnidadExtraida;interpretado:Investigacion|null;incidencias:string[]};
function index(x:unknown,max:number):x is number{return typeof x==='number'&&Number.isInteger(x)&&x>=0&&x<max;}
// Mapping is explicit per field, never guessed from a header, blank, Excel serial, or PDF line.
export function mapearInvestigacion(unidad:UnidadExtraida,raw:unknown):VistaExtraida{
 const original=unidad;const error=(...incidencias:string[])=>({original,interpretado:null,incidencias});
 if(!objeto(raw)||!exacto(raw,['titulo','autor','realizacion','publicacion','descripcion'])||!index(raw.titulo,unidad.celdas.length)||!index(raw.autor,unidad.celdas.length)||!['realizacion','publicacion','descripcion'].every(k=>raw[k]===null||index(raw[k],unidad.celdas.length)))return error('MAPEO_INVALIDO');
 const m=raw as MapaInvestigacion,used=Object.values(m).filter(x=>x!==null);if(new Set(used).size!==used.length)return error('ORIGEN_REPETIDO');
 const issues:string[]=[];const value=(i:number|null,field:string,fecha=false):string|null=>{if(i===null)return null;const c:Celda=unidad.celdas[i];if(c.tipo==='VACIO')return null;if(c.tipo!=='TEXTO'&&!(fecha&&c.tipo==='FECHA_ORIGINAL')){issues.push(field+': TIPO_NO_INTERPRETADO');return null;}return c.valor?.trim()||null;};
 const d={titulo:value(m.titulo,'titulo'),autores:[{nombre:value(m.autor,'autor'),referencia:null}],realizacion:value(m.realizacion,'realizacion',true),publicacion:value(m.publicacion,'publicacion',true),descripcion:value(m.descripcion,'descripcion')};
 const parsed=datosInvestigacion(d);if(!parsed)issues.push('VALIDACION_DESTINO');return {original,interpretado:issues.length?null:parsed,incidencias:issues};
}
export function selloRevisionImportacion(id:string,revision:number,unidad:UnidadExtraida,d:Investigacion|null,coincidencias:readonly Coincidencia[]){return createHash('sha256').update(JSON.stringify([ESQUEMA_IMPORTACION_INVESTIGACION,id,revision,unidad,d,[...coincidencias].sort((a,b)=>a.id.localeCompare(b.id))])).digest('hex');}
// No writes. Validate an explicit proposed operation against the currently reviewed snapshot.
export function propuestaInvestigacion(v:unknown,actual:{id:string;revision:number;original:UnidadExtraida;coincidencias:readonly Coincidencia[]}){
 if(!objeto(v)||!exacto(v,['operacion','datos','coincidencia','motivo','sello'])||!hashValido(v.sello)||!(v.motivo===null||texto(v.motivo,500)))return null;
 if(!idValido(actual.id)||!Number.isSafeInteger(actual.revision)||actual.revision<1)return null;
 if(v.operacion==='EXCLUIR')return v.datos===null&&v.coincidencia===null&&texto(v.motivo,500)&&v.sello===selloRevisionImportacion(actual.id,actual.revision,actual.original,null,actual.coincidencias)?{operacion:'EXCLUIR' as const,datos:null,coincidencia:null,motivo:v.motivo.trim()}:null;
 const d=datosInvestigacion(v.datos);if(!d||actual.coincidencias.length>20||actual.coincidencias.some(x=>x.identidad)||v.sello!==selloRevisionImportacion(actual.id,actual.revision,actual.original,d,actual.coincidencias))return null;
 if(v.operacion==='CREAR'&&v.coincidencia===null&&(!actual.coincidencias.length||texto(v.motivo,500)))return {operacion:'CREAR' as const,datos:d,coincidencia:null,motivo:v.motivo};
 if(v.operacion==='CORREGIR'&&idValido(v.coincidencia)&&actual.coincidencias.some(x=>x.id===v.coincidencia)&&texto(v.motivo,500))return {operacion:'CORREGIR' as const,datos:d,coincidencia:v.coincidencia,motivo:v.motivo.trim()};
 return null;
}
