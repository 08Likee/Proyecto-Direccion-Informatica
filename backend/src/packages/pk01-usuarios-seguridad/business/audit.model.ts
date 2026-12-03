export const AUDIT_PERMISSION='CU04_CONSULTAR_AUDITORIA_M01_BETA';
export const AUDIT_SCOPES={M01:AUDIT_PERMISSION,M02:'CU04_CONSULTAR_AUDITORIA_M02_BETA',M04:'CU04_CONSULTAR_AUDITORIA_M04_BETA'} as const;
export type AuditScope=keyof typeof AUDIT_SCOPES;
export const auditScopes=(p:{permisos:readonly string[]}):AuditScope[]=>(Object.keys(AUDIT_SCOPES) as AuditScope[]).filter(m=>p.permisos.includes(AUDIT_SCOPES[m]));
export const AUDIT_ACTIONS=['INICIO_SESION','CIERRE_SESION','CAMBIO_PREFERENCIAS','CAMBIO_NOMBRE_VISIBLE','CAMBIO_CONTRASENA','CONSULTAR_CUENTAS','CONSULTAR_DETALLE_AUDITORIA','CONSULTAR_ROLES','CREAR_ROL','MODIFICAR_PERMISOS_ROL','RECTIFICAR_IDENTIFICADOR','DESACTIVAR_CUENTA','REACTIVAR_CUENTA','MODIFICAR_ASIGNACIONES','CREAR_CUENTA','CAPTURA_INVITACION','ENTREGA_ENLACE_SEGURIDAD','CAPTURA_RECUPERACION','ACTIVAR_CUENTA','RECUPERAR_CONTRASENA','INICIAR_TRANSFERENCIA','ACEPTAR_TRANSFERENCIA','RECHAZAR_TRANSFERENCIA','CANCELAR_TRANSFERENCIA','TRANSFERENCIA_IDENTIDAD_FALLIDA','SOLICITAR_CORREO','CANCELAR_CORREO','CONFIRMAR_CORREO','CAPTURA_VERIFICACION_CORREO','CAMBIO_FOTOGRAFIA','RETIRAR_FOTOGRAFIA','CONSULTAR_CORRESPONDENCIA','REGISTRAR_CORRESPONDENCIA','CORREGIR_CORRESPONDENCIA','REGISTRAR_ACTUACION_CORRESPONDENCIA','CONSULTAR_SOLICITUDES','CONSULTAR_SOLICITUD','CONSULTAR_RESPALDOS_SOLICITUD','REGISTRAR_SOLICITUD','CORREGIR_SOLICITUD','RESOLVER_SOLICITUD','CONSULTAR_ARCHIVOS','ADJUNTAR_ARCHIVO','DESCARGAR_ARCHIVO','REUTILIZAR_ARCHIVO','LEER_AVISO','HABILITAR_PUSH','REVOCAR_PUSH','MARCAR_NO_LEIDO','CREAR_BORRADOR','EDITAR_BORRADOR','PREPARAR_NUEVA_VERSION','PUBLICAR_VERSION','RETIRAR_VERSION','ADJUNTAR_ARCHIVO_PUBLICACION','DESVINCULAR_ARCHIVO_PUBLICACION','DESCARGAR_ADJUNTO_PUBLICACION','PREPARAR_LISTADO_RESULTADOS','PUBLICAR_LISTADO_RESULTADOS','RECUPERAR_TITULARIDAD','CANCELAR_TRANSFERENCIA_EXTRAORDINARIA','CORREGIR_LISTADO_RESULTADOS','PREPARAR_VERSION_RESULTADOS'] as const;
export const AUDIT_RESULTS=['EXITOSO','FALLIDO'] as const;
export const auditId=(value:unknown):value is string=>typeof value==='string'&&/^[1-9]\d{0,18}$/.test(value)&&BigInt(value)<=9223372036854775807n;
export const canReadAudit=(p:{permisos:string[]})=>auditScopes(p).length>0;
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
 if(modulo&&!Object.hasOwn(AUDIT_SCOPES,modulo)||accion&&!AUDIT_ACTIONS.some(v=>v===accion)||recurso&&!['CUENTA_PERSONAL','AUDITORIA','ROL','TRANSFERENCIA_TITULARIDAD','SIN_RECURSO','CORRESPONDENCIA','SOLICITUD_ESTUDIANTIL','NOTIFICACION','VERSION_PUBLICACION'].includes(recurso)||resultado&&!AUDIT_RESULTS.some(v=>v===resultado)||canal&&!['WEB','CLI'].includes(canal))return;
 const raw=q.pagina??'1';if(typeof raw!=='string'||!/^\d{1,3}$/.test(raw))return;
 const pagina=Number(raw);if(pagina<1||pagina>500)return;
 return {desde,hasta,actor,modulo,accion,recurso,resultado,canal,pagina};
}
