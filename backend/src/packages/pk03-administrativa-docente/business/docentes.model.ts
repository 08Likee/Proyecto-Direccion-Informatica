import { createHash } from 'node:crypto';
import { exacto, fechaValida, hashValido, idValido, objeto, texto } from './profesionales.model';

// CU-11 / CU-12. Catálogo técnico inicial derivado de RF-12 y D-30.4.
export const TIPOS_DOCENTES = ['INTERINATO', 'SUPLENCIA', 'ANIO_SABATICO'] as const;
export const NATURALEZAS_DOCENTES = ['SOLICITUD_INDIVIDUAL', 'COBERTURA'] as const;
export const ESTADOS_DOCENTES = ['PENDIENTE', 'ACEPTADO', 'RECHAZADO', 'SIN_DECISION_INDIVIDUAL'] as const;
export type TipoDocente = typeof TIPOS_DOCENTES[number];
export type NaturalezaDocente = typeof NATURALEZAS_DOCENTES[number];
export type EstadoDocente = typeof ESTADOS_DOCENTES[number];
export type ModalidadDocente = 'PRESENCIAL' | 'VIRTUAL' | 'AMBAS';
export type DatosDocentes = {
  naturaleza: NaturalezaDocente; tipo: TipoDocente; nombre: string | null;
  cobertura: string | null; fecha: string; modalidad: ModalidadDocente | null;
  periodo: string | null; profesional: string | null;
};
const pertenece = <T extends string>(v: unknown, a: readonly T[]): v is T => typeof v === 'string' && a.includes(v as T);
const opcionalTexto = (v: unknown, max: number): v is string | null => v === null || texto(v, max);
const opcionalId = (v: unknown): v is string | null => v === null || idValido(v);
const nombreValido = (v: unknown): v is string => texto(v, 120) && /^[\p{L}][\p{L}\p{M}]*(?:[ '\u2019-][\p{L}][\p{L}\p{M}]*)*$/u.test(v.trim());
const trim = (v: string | null) => v === null ? null : v.trim();
export function fechaBolivia(ahora = new Date()): string {
  const parts = new Intl.DateTimeFormat('en-CA', {timeZone:'America/La_Paz', year:'numeric', month:'2-digit', day:'2-digit'}).formatToParts(ahora);
  return ['year','month','day'].map(k => parts.find(p => p.type === k)!.value).join('-');
}
export function datosDocentes(v: unknown, hoy: string, tiposCobertura: readonly TipoDocente[], nueva=false): DatosDocentes | null {
  if (!objeto(v) || !exacto(v, ['naturaleza','tipo','nombre','cobertura','fecha','modalidad','periodo','profesional'])) return null;
  if (!pertenece(v.naturaleza, NATURALEZAS_DOCENTES) || !pertenece(v.tipo,TIPOS_DOCENTES) || !fechaValida(hoy) || !fechaValida(v.fecha) || v.fecha > hoy || !opcionalTexto(v.cobertura,500) || !opcionalId(v.periodo) || !opcionalId(v.profesional)) return null;
  if (v.nombre !== null && !nombreValido(v.nombre)) return null;
  if (v.modalidad !== null && !pertenece(v.modalidad,['PRESENCIAL','VIRTUAL','AMBAS'] as const)) return null;
  if (nueva && (v.profesional!==null || !v.nombre)) return null;
  if (v.naturaleza === 'SOLICITUD_INDIVIDUAL' && (!v.nombre || (!v.profesional&&!nueva) || !v.periodo || v.modalidad === 'AMBAS')) return null;
  // El catálogo cobertura/tipo debe confirmarse antes de habilitar el flujo; no se supone una regla institucional.
  if (v.naturaleza === 'COBERTURA' && (!v.cobertura || !tiposCobertura.includes(v.tipo) || (v.nombre === null) !== (v.profesional === null&&!nueva))) return null;
  return {naturaleza:v.naturaleza,tipo:v.tipo,nombre:trim(v.nombre),cobertura:trim(v.cobertura),fecha:v.fecha,modalidad:v.modalidad,periodo:v.periodo,profesional:v.profesional};
}
export function estadoDocente(naturaleza: NaturalezaDocente, resultado: 'ACEPTADO' | 'RECHAZADO' | null): EstadoDocente {
  if (naturaleza === 'COBERTURA') {
    if (resultado !== null) throw new Error('Cobertura no admite decisión individual');
    return 'SIN_DECISION_INDIVIDUAL';
  }
  return resultado ?? 'PENDIENTE';
}
export type RespaldoDocente = {id:string;funcion:string;sustento:boolean};
export function versionDocente(datos:DatosDocentes, estado:EstadoDocente, respaldos:readonly RespaldoDocente[]):string {
  const campos=[datos.naturaleza,datos.tipo,datos.nombre,datos.cobertura,datos.fecha,datos.modalidad,datos.periodo,datos.profesional];
  return createHash('sha256').update(JSON.stringify([campos,estado,[...respaldos].sort((a,b)=>a.id.localeCompare(b.id)).map(a=>[a.id,a.funcion,a.sustento])])).digest('hex');
}
export function decisionDocente(v:unknown,hoy:string,fechaSolicitud:string){
  if(!objeto(v)||!exacto(v,['resultado','fundamento','fecha','respaldo','version','confirmado','referenciaRequisitos'])||v.confirmado!==true||!pertenece(v.resultado,['ACEPTADO','RECHAZADO'] as const)||!fechaValida(hoy)||!fechaValida(fechaSolicitud)||!fechaValida(v.fecha)||v.fecha<fechaSolicitud||v.fecha>hoy||!texto(v.fundamento,1000)||!idValido(v.respaldo)||!hashValido(v.version)||!opcionalTexto(v.referenciaRequisitos,500))return null;
  // RF-12 deja requisitos particulares pendientes: no declarar cumplimiento automático.
  if(v.resultado==='ACEPTADO'&&!v.referenciaRequisitos)return null;
  return {resultado:v.resultado,fundamento:v.fundamento.trim(),fecha:v.fecha,respaldo:v.respaldo,version:v.version,referenciaRequisitos:trim(v.referenciaRequisitos)};
}
export function filtrosDocentes(v:unknown){
  if(!objeto(v)||Object.keys(v).some(k=>!['tipo','naturaleza','q','periodo','modalidad','estado','pagina'].includes(k)))return null;
  const {tipo='',naturaleza='',q='',periodo='',modalidad='',estado='',pagina='1'}=v;
  if(!(tipo===''||pertenece(tipo,TIPOS_DOCENTES))||!(naturaleza===''||pertenece(naturaleza,NATURALEZAS_DOCENTES))||!(q===''||texto(q,150))||!(periodo===''||idValido(periodo))||!(modalidad===''||pertenece(modalidad,['PRESENCIAL','VIRTUAL','AMBAS'] as const))||!(estado===''||pertenece(estado,ESTADOS_DOCENTES))||typeof pagina!=='string'||!/^\d{1,3}$/.test(pagina)||+pagina<1||+pagina>500)return null;
  return {tipo:tipo||null,naturaleza:naturaleza||null,q:q.trim()||null,periodo:periodo||null,modalidad:modalidad||null,estado:estado||null,pagina:+pagina};
}
export type FiltrosDocentes=NonNullable<ReturnType<typeof filtrosDocentes>>;
// CU-13 proceso 4: catálogo de resultado explícitamente pendiente en RF-13.
// El validador recibe únicamente códigos previamente aprobados, no los inventa.
export function invitacionDocente(v:unknown,hoy:string,catalogo:readonly string[]){
  if(!objeto(v)||!exacto(v,['registro','perfil','cv','fecha','contexto','referencia','resultado','evidencia','confirmado','motivoCoincidencia'])||v.confirmado!==true||!idValido(v.registro)||!idValido(v.perfil)||!idValido(v.cv)||!fechaValida(hoy)||!fechaValida(v.fecha)||v.fecha>hoy||!texto(v.contexto,1000)||!texto(v.referencia,250)||!opcionalId(v.evidencia)||!opcionalTexto(v.motivoCoincidencia,500))return null;
  if(v.resultado!==null&&(!texto(v.resultado,30)||!catalogo.includes(v.resultado)))return null;
  return {registro:v.registro,perfil:v.perfil,cv:v.cv,fecha:v.fecha,contexto:v.contexto.trim(),referencia:v.referencia.trim(),resultado:v.resultado,evidencia:v.evidencia,motivoCoincidencia:trim(v.motivoCoincidencia)};
}

// Catálogos técnicos provisionales de aceptación, no normativa laboral.
// La cobertura de interinato es explícita en RF-12; suplencia corresponde a una necesidad de reemplazo.
export const TIPOS_COBERTURA_BETA: readonly TipoDocente[] = ['INTERINATO','SUPLENCIA'];
export const DOCENTE={leer:'CU11_CONSULTAR_DOCENTES_BETA',crear:'CU11_REGISTRAR_DOCENTES_BETA',editar:'CU11_CORREGIR_DOCENTES_BETA',documentos:'CU11_DOCUMENTOS_DOCENTES_BETA',resolver:'CU12_RESOLVER_DOCENTES_BETA',invitaciones:'CU13_INVITACIONES_BETA'} as const;
export const FUNCIONES_DOCENTES=['CARTA','RESPALDO'] as const;
export function identidadNueva(v:unknown){
 if(!objeto(v)||!exacto(v,['registro','cedula'])||!opcionalTexto(v.registro,50)||!opcionalTexto(v.cedula,50))return null;
 return {registro:trim(v.registro),cedula:trim(v.cedula)};
}
export type IdentidadNueva=NonNullable<ReturnType<typeof identidadNueva>>;
export function respaldoDocenteFisico(v:unknown){
 if(!objeto(v)||!exacto(v,['nombre','referencia','funcion'])||!texto(v.nombre,160)||!texto(v.referencia,250)||!pertenece(v.funcion,FUNCIONES_DOCENTES))return null;
 return {nombre:v.nombre.trim(),referencia:v.referencia.trim(),funcion:v.funcion};
}
export function selloDocente(d:DatosDocentes,nueva:IdentidadNueva|null,excluir:string|null,identidades:readonly unknown[],registros:readonly unknown[]){
 return createHash('sha256').update(JSON.stringify([d,nueva,excluir,identidades,registros])).digest('hex');
}
export function revisarDocente(v:unknown){
 if(!objeto(v)||!exacto(v,['sello','motivo'])||!hashValido(v.sello)||!opcionalTexto(v.motivo,500))return null;
 return {sello:v.sello,motivo:trim(v.motivo)};
}
export const RESULTADOS_INVITACION_BETA=['ACEPTADA','RECHAZADA','SIN_RESPUESTA','CANCELADA'] as const;
export function resultadoInvitacion(v:unknown,catalogo:readonly string[]){
 if(!objeto(v)||!exacto(v,['anterior','resultado','motivo','confirmado'])||v.confirmado!==true||!texto(v.motivo,500))return null;
 if(v.anterior!==null&&(typeof v.anterior!=='string'||!catalogo.includes(v.anterior)))return null;
 if(typeof v.resultado!=='string'||!catalogo.includes(v.resultado)||v.resultado===v.anterior)return null;
 return {anterior:v.anterior,resultado:v.resultado,motivo:v.motivo.trim()};
}
