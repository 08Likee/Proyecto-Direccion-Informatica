import {createHash} from 'node:crypto';
import {exacto,fechaValida,hashValido,idValido,objeto,texto} from './profesionales.model';
export const POA={leer:'CU10_CONSULTAR_POA_BETA',gestionar:'CU10_GESTIONAR_POA_BETA',documentos:'CU10_EVIDENCIAS_POA_BETA',presupuesto:'CU10_PRESUPUESTO_POA_BETA'} as const;
// RF-09: propuesta provisional, no catálogo institucional definitivo.
export const ESTADOS_POA=['PENDIENTE','EN_EJECUCION','EJECUTADO','NO_EJECUTADO'] as const;
export type EstadoPoa=typeof ESTADOS_POA[number];
const estado=(v:unknown):v is EstadoPoa=>typeof v==='string'&&ESTADOS_POA.includes(v as EstadoPoa);
const opt=(v:unknown,n:number):v is string|null=>v===null||texto(v,n);
const trim=(v:string|null)=>v===null?null:v.trim();
export const gestionValida=(v:unknown):v is number=>typeof v==='number'&&Number.isInteger(v)&&v>=1&&v<=9999;
const monedas=new Set(Intl.supportedValuesOf('currency'));
export const importeValido=(v:unknown):v is string=>typeof v==='string'&&/^(?:0|[1-9]\d{0,11})(?:\.\d{1,2})?$/.test(v);
export function fuenteFisica(v:unknown){return objeto(v)&&exacto(v,['nombre','referencia'])&&texto(v.nombre,160)&&texto(v.referencia,250)?{nombre:v.nombre.trim(),referencia:v.referencia.trim()}:null;}
export function planPoa(v:unknown){
 if(!objeto(v)||!exacto(v,['gestion','codigo','presupuesto','fuente','confirmado'])||v.confirmado!==true||!gestionValida(v.gestion)||!opt(v.codigo,100)||!Array.isArray(v.presupuesto)||v.presupuesto.length>30)return null;
 const presupuesto:{concepto:string;importe:string;moneda:string}[]=[];
 for(const x of v.presupuesto){if(!objeto(x)||!exacto(x,['concepto','importe','moneda'])||!texto(x.concepto,150)||!importeValido(x.importe)||typeof x.moneda!=='string'||!/^[A-Z]{3}$/.test(x.moneda)||!monedas.has(x.moneda))return null;presupuesto.push({concepto:x.concepto.trim(),importe:x.importe,moneda:x.moneda});}
 const fuente=v.fuente===null?null:fuenteFisica(v.fuente);if(v.fuente!==null&&!fuente)return null;
 return {gestion:v.gestion,codigo:trim(v.codigo),presupuesto,fuente};
}
export type PlanEntrada=NonNullable<ReturnType<typeof planPoa>>;
export function actividadPoa(v:unknown,gestion:number){
 if(!objeto(v)||!exacto(v,['identificacion','descripcion','inicio','fin','estadoInicial','responsable','externo'])||!texto(v.identificacion,100)||!texto(v.descripcion,1500)||!fechaValida(v.inicio)||!fechaValida(v.fin)||v.inicio>v.fin||!gestionValida(gestion)||![v.inicio,v.fin].every(x=>Number(x.slice(0,4))===gestion)||!estado(v.estadoInicial)||!(v.responsable===null||idValido(v.responsable))||!opt(v.externo,300)||v.responsable!==null&&v.externo!==null)return null;
 return {identificacion:v.identificacion.trim(),descripcion:v.descripcion.trim(),inicio:v.inicio,fin:v.fin,estadoInicial:v.estadoInicial,responsable:v.responsable,externo:trim(v.externo)};
}
export type ActividadEntrada=NonNullable<ReturnType<typeof actividadPoa>>;
export function seguimientoPoa(v:unknown,hoy:string){
 if(!objeto(v)||!exacto(v,['estado','inicioReal','finReal','version','confirmado','evidencia','discrepanciaRevisada'])||v.confirmado!==true||typeof v.discrepanciaRevisada!=='boolean'||!hashValido(v.version)||!estado(v.estado)||!fechaValida(hoy))return null;
 if(!(v.inicioReal===null||fechaValida(v.inicioReal)&&v.inicioReal<=hoy)||!(v.finReal===null||fechaValida(v.finReal)&&v.finReal<=hoy)||v.inicioReal!==null&&v.finReal!==null&&v.inicioReal>v.finReal)return null;
 const evidencia=v.evidencia===null?null:fuenteFisica(v.evidencia);if(v.evidencia!==null&&!evidencia)return null;
 return {estado:v.estado,inicioReal:v.inicioReal,finReal:v.finReal,version:v.version,evidencia,discrepanciaRevisada:v.discrepanciaRevisada};
}
export type SeguimientoEntrada=NonNullable<ReturnType<typeof seguimientoPoa>>;
export function discrepanciaPoa(a:Pick<ActividadEntrada,'inicio'|'fin'>,s:Pick<SeguimientoEntrada,'inicioReal'|'finReal'>){return Boolean(s.inicioReal&&(s.inicioReal<a.inicio||s.inicioReal>a.fin)||s.finReal&&(s.finReal<a.inicio||s.finReal>a.fin));}
export function versionPoa(plan:unknown,actividad:unknown){return createHash('sha256').update(JSON.stringify([plan,actividad])).digest('hex');}
export function filtrosPoa(v:unknown){
 if(!objeto(v)||Object.keys(v).some(k=>!['estado','desde','hasta','pagina'].includes(k)))return null;
 const {estado:e='',desde='',hasta='',pagina='1'}=v;
 if(!(e===''||estado(e))||!(desde===''||fechaValida(desde))||!(hasta===''||fechaValida(hasta))||desde&&hasta&&desde>hasta||typeof pagina!=='string'||!/^\d{1,3}$/.test(pagina)||+pagina<1||+pagina>500)return null;
 return {estado:e||null,desde:desde||null,hasta:hasta||null,pagina:+pagina};
}
