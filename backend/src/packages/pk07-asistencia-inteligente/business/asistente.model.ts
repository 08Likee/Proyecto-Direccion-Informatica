import {createHash} from 'node:crypto';
import {ambitoValido,filtrosBusqueda} from '../../pk06-servicios-institucionales/business/busqueda.model';
import type {FiltrosBusqueda,AmbitoBusqueda} from '../../pk06-servicios-institucionales/business/busqueda.model';
import type {FuenteBusqueda} from '../../pk06-servicios-institucionales/data/busqueda.repository';
export const ASISTENTE='CU31_USAR_ASISTENTE_BETA';
export const MAX_TURNOS=50, MAX_FUENTES=5;
export type Modo='GENERAL'|'INSTITUCIONAL'|'OPERACION'|'DOCUMENTAL';
export type Idioma='es'|'en';
const record=(v:unknown):v is Record<string,unknown>=>!!v&&typeof v==='object'&&!Array.isArray(v);
const exact=(v:Record<string,unknown>,keys:string[])=>Object.keys(v).every(k=>keys.includes(k));
export const idChat=(v:unknown):v is string=>typeof v==='string'&&/^[1-9]\d{0,18}$/.test(v)&&BigInt(v)<=9223372036854775807n;
export const mensajeValido=(v:unknown,max=4000):v is string=>typeof v==='string'&&v.trim().length>0&&v.length<=max&&!/[\x00-\x08\x0b\x0c\x0e-\x1f\x7f]/u.test(v);
export type Criterios={ambito:AmbitoBusqueda;q:string;tipo?:string;estado?:string;modalidad?:string;gestion?:string;periodo?:string;desde?:string;hasta?:string;fechaBase?:string;naturalezaDocente?:string};
export function criterios(v:unknown):{original:Criterios;filtros:FiltrosBusqueda}|null{
 if(!record(v)||!exact(v,['ambito','q','tipo','estado','modalidad','gestion','periodo','desde','hasta','fechaBase','naturalezaDocente'])||!ambitoValido(v.ambito)||typeof v.q!=='string'||!Object.values(v).every(x=>typeof x==='string'))return null;
 if(!v.q.trim()&&!['tipo','estado','modalidad','gestion','periodo','desde','hasta'].some(k=>typeof v[k]==='string'&&(v[k] as string).trim()))return null;
 const f=filtrosBusqueda({...v,clase:'registro',pagina:'1'});if(!f)return null;
 return {original:v as Criterios,filtros:f};
}
export type Calculo='CONTAR'|'CONTAR_DOCENTES';
export type Turno={modo:Modo;texto:string;idioma:Idioma;version:number;filtros?:Criterios;consentimientoLocal?:true;consentimientoGroq?:true;calculo?:Calculo;canal?:'VOZ'};
export function turno(v:unknown):Turno|null{
 if(!record(v)||!exact(v,['modo','texto','idioma','version','filtros','consentimientoLocal','consentimientoGroq','confirmar','calculo','canal'])||v.confirmar!==true||!mensajeValido(v.texto)||!(v.idioma==='es'||v.idioma==='en')||typeof v.version!=='number'||!Number.isInteger(v.version)||v.version<0||v.version>MAX_TURNOS*2||v.version%2!==0)return null;
 if(v.consentimientoGroq!==undefined&&(v.consentimientoGroq!==true||v.modo!=='GENERAL'||v.consentimientoLocal!==undefined))return null;
 if(v.canal!==undefined&&v.canal!=='VOZ')return null;
 if(v.calculo!==undefined&&(v.modo!=='INSTITUCIONAL'||v.calculo!=='CONTAR'&&v.calculo!=='CONTAR_DOCENTES'))return null;
 const base={texto:v.texto,idioma:v.idioma as Idioma,version:v.version,...(v.canal==='VOZ'?{canal:'VOZ' as const}:{})};
 if(v.modo==='GENERAL'&&v.filtros===undefined&&(v.consentimientoLocal===undefined||v.consentimientoLocal===true))return {...base,modo:v.modo,...(v.consentimientoLocal===true?{consentimientoLocal:true as const}:{}),...(v.consentimientoGroq===true?{consentimientoGroq:true as const}:{})};
 if(v.modo==='OPERACION'&&v.filtros===undefined&&v.consentimientoLocal===undefined)return {...base,modo:v.modo};
 if(v.modo==='INSTITUCIONAL'&&v.consentimientoLocal===undefined){const f=criterios(v.filtros);if(f&&(v.calculo!=='CONTAR_DOCENTES'||f.original.ambito==='docentes'&&f.original.naturalezaDocente==='SOLICITUD_INDIVIDUAL'))return {...base,modo:v.modo,filtros:f.original,...(v.calculo?{calculo:v.calculo as Calculo}:{})};}
 return null;
}
export function pagina(v:unknown){return typeof v==='string'&&/^[1-9]\d{0,2}$/.test(v)&&Number(v)<=500?Number(v):null;}
// Minimize the projected data. Never include raw indexed text, documents, storage or hashes.
export function fuenteMinima(f:FuenteBusqueda){return {ambito:f.ambito,id:f.id,padre:f.padre,titulo:f.titulo,referencia:f.referencia,fecha:f.fecha,fechaAlterna:f.fechaAlterna,gestion:f.gestion,periodo:f.periodo,periodoNombre:f.periodoNombre,tipo:f.tipo,estado:f.estado,modalidad:f.modalidad,coincidencia:f.coincidencia};}
export type FuenteMinima=ReturnType<typeof fuenteMinima>;
export function resultado(rows:readonly FuenteBusqueda[]){return {fuentes:rows.slice(0,MAX_FUENTES).map(fuenteMinima),limitado:rows.length>MAX_FUENTES};}
export type Resultado=ReturnType<typeof resultado>&{total?:string;sinIdentidad?:string;calculo?:'CONTAR_DOCENTES'};
export const selloResultado=(r:Resultado)=>createHash('sha256').update(JSON.stringify(r)).digest('hex');
export function textoInstitucional(r:Resultado,idioma:Idioma){const n=r.fuentes.length;if(r.calculo==='CONTAR_DOCENTES')return idioma==='es'?`Docentes distintos con identidad profesional registrada: ${r.total}. Solicitudes sin identidad vinculada: ${r.sinIdentidad}. ${r.sinIdentidad==='0'?'Conteo exacto de identidades vinculadas.':'El total de personas no puede determinarse exactamente; no se deduplican nombres.'} Se muestran ${n} solicitudes como evidencia de ejemplo, no una lista completa de personas.`:`Distinct faculty members with linked professional identity: ${r.total}. Requests without linked identity: ${r.sinIdentidad}. ${r.sinIdentidad==='0'?'Exact count of linked identities.':'The exact number of people cannot be determined; names are not deduplicated.'} Showing ${n} sample requests, not a complete list of people.`;if(r.total!==undefined)return idioma==='es'?`Conteo exacto de registros autorizados que coinciden con los filtros: ${r.total}. Se muestran ${n} fuentes de ejemplo; no constituyen el conjunto completo. No se analizaron archivos ni se estimaron datos ausentes.`:`Exact count of authorized records matching the filters: ${r.total}. Showing ${n} sample sources, not the complete set. No files analyzed or missing values estimated.`;return idioma==='es'?`Consulta convencional de registros autorizados. ${n?`Se muestran ${n} coincidencias${r.limitado?' (existen más resultados)':''}. No es un total institucional.`:'No se encontraron coincidencias para estos criterios en el ámbito autorizado.'} No se analizó contenido de archivos ni se verificaron fuentes externas. Para una consulta diferente, ajustá la pregunta o los filtros.`:`Conventional lookup of authorized records. ${n?`Showing ${n} matches${r.limitado?' (more results exist)':''}. This is not an institutional total.`:'No matches for these criteria in the authorized scope.'} File contents and external sources were not analyzed. Adjust the question or filters for another lookup.`;}
export const textoOperacion=(i:Idioma)=>i==='es'?'Este asistente es de solo lectura. Las altas, modificaciones, resoluciones y publicaciones deben realizarse mediante los módulos autorizados. CU-32 aún no está habilitado. No se ejecutó ninguna operación de negocio.':'This assistant is read-only. Use authorized modules to create, modify, decide or publish. CU-32 is not enabled. No business operation was performed.';
export const textoIndisponible=(i:Idioma)=>i==='es'?'La respuesta de conocimiento general no está disponible. No se consultaron registros institucionales ni se generó una respuesta ficticia. Podés seguir utilizando la consulta institucional convencional.':'General knowledge response unavailable. No institutional records were queried and no response was fabricated. Conventional institutional lookup remains available.';

// Display only actual, validated criteria, not the internal JSON contract.
export function textoCriterios(f:Criterios,i:Idioma){
 const labels:Record<string,[string,string]>={ambito:['Ámbito','Scope'],q:['Términos','Terms'],tipo:['Tipo','Type'],estado:['Estado','Status'],modalidad:['Modalidad','Mode'],gestion:['Gestión','Year'],periodo:['Identificador de período','Term identifier'],desde:['Desde','From'],hasta:['Hasta','To'],fechaBase:['Fecha de referencia','Reference date'],naturalezaDocente:['Naturaleza','Record kind']};
 const names:Record<string,[string,string]>={correspondencia:['Correspondencia','Correspondence'],especial:['Casos especiales','Special cases'],tramite:['Trámites estudiantiles','Student procedures'],profesionales:['Perfiles profesionales','Professional profiles'],poa:['Plan Operativo Anual','Annual operating plan'],actividad:['Actividades del POA','Annual plan activities'],eventos:['Eventos institucionales','Institutional events'],ambientes:['Solicitudes de ambientes','Room requests'],titulacion:['Antecedentes de titulación','Degree records'],investigacion:['Trabajos de investigación','Research works'],publicaciones:['Publicaciones institucionales','Institutional publications'],INICIO_PREVISTO:['Inicio previsto','Planned start'],INICIO_REAL:['Inicio real','Actual start'],REALIZACION:['Realización','Completion'],PUBLICACION:['Publicación','Publication'],docentes:['Solicitudes y cobertura docentes','Faculty requests and coverage'],SOLICITUD_INDIVIDUAL:['Solicitud individual','Individual request'],COBERTURA:['Cobertura','Coverage'],SUPLENCIA:['Suplencia','Substitution'],INTERINATO:['Interinato','Interim'],ANIO_SABATICO:['Año sabático','Sabbatical'],ACEPTADO:['Aceptado','Accepted'],RECHAZADO:['Rechazado','Rejected'],PENDIENTE:['Pendiente','Pending']};
 const lang=i==='es'?0:1;return (lang===0?'Criterios aplicados:':'Applied criteria:')+'\n'+Object.entries(f).filter(([k,v])=>labels[k]&&v.trim()).map(([k,v])=>labels[k][lang]+': '+(k==='q'?v:names[v]?.[lang]??v)).join('\n')+(f.ambito==='docentes'&&f.naturalezaDocente&&f.gestion?'\n'+(lang===0?'La gestión corresponde al período académico documentado; no se infieren períodos ausentes.':'The year refers to the documented academic term; missing terms are not inferred.'):'');
}
