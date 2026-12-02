export const AUDIT_PERMISSION='CU04_CONSULTAR_AUDITORIA_M01_BETA';
export const AUDIT_ACTIONS=['INICIO_SESION','CIERRE_SESION','CAMBIO_PREFERENCIAS','CAMBIO_NOMBRE_VISIBLE','CAMBIO_CONTRASENA','CONSULTAR_CUENTAS','CONSULTAR_DETALLE_AUDITORIA','CONSULTAR_ROLES','CREAR_ROL','MODIFICAR_PERMISOS_ROL','RECTIFICAR_IDENTIFICADOR','DESACTIVAR_CUENTA','REACTIVAR_CUENTA','MODIFICAR_ASIGNACIONES','CREAR_CUENTA','CAPTURA_INVITACION','CAPTURA_RECUPERACION','ACTIVAR_CUENTA','RECUPERAR_CONTRASENA'] as const;
export const AUDIT_RESULTS=['EXITOSO','FALLIDO'] as const;
export const auditId=(value:unknown):value is string=>typeof value==='string'&&/^[1-9]\d{0,18}$/.test(value)&&BigInt(value)<=9223372036854775807n;
export const canReadAudit=(p:{permisos:string[]})=>p.permisos.includes(AUDIT_PERMISSION);
const validDate=(x:string)=>/^\d{4}-\d{2}-\d{2}$/.test(x)&&x.slice(0,4)!=='0000'&&!Number.isNaN(Date.parse(x+'T00:00:00Z'))&&new Date(x+'T00:00:00Z').toISOString().slice(0,10)===x;
export type AuditFilters={desde:string|null;hasta:string|null;actor:string|null;modulo:string|null;accion:string|null;recurso:string|null;resultado:string|null;canal:string|null;pagina:number};
export function auditFilters(value:unknown):AuditFilters|undefined {
 if(!value||typeof value!=='object'||Array.isArray(value))return;
 const q=value as Record<string,unknown>;
 if(Object.keys(q).some(k=>!['desde','hasta','actor','modulo','accion','recurso','resultado','canal','pagina'].includes(k)))return;
 const read=(k:string):string|null|undefined=>q[k]===undefined||q[k]===''?null:typeof q[k]==='string'&&q[k].length<=80?q[k] as string:undefined;
 const desde=read('desde'),hasta=read('hasta'),actor=read('actor'),modulo=read('modulo'),accion=read('accion'),recurso=read('recurso'),resultado=read('resultado'),canal=read('canal');
 if(desde===undefined||hasta===undefined||actor===undefined||modulo===undefined||accion===undefined||recurso===undefined||resultado===undefined||canal===undefined)return;
 if((desde&&!validDate(desde))||(hasta&&!validDate(hasta))||(desde&&hasta&&desde>hasta))return;
 if(actor&&actor!=='DESCONOCIDO'&&!auditId(actor))return;
 if(modulo&&modulo!=='M01'||accion&&!AUDIT_ACTIONS.some(v=>v===accion)||recurso&&!['CUENTA_PERSONAL','AUDITORIA','ROL','SIN_RECURSO'].includes(recurso)||resultado&&!AUDIT_RESULTS.some(v=>v===resultado)||canal&&canal!=='WEB')return;
 const raw=q.pagina??'1';if(typeof raw!=='string'||!/^\d{1,3}$/.test(raw))return;
 const pagina=Number(raw);if(pagina<1||pagina>500)return;
 return {desde,hasta,actor,modulo,accion,recurso,resultado,canal,pagina};
}
