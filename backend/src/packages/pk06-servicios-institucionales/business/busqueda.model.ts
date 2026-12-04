import {idValido,fechaValida,objeto,texto} from '../../pk03-administrativa-docente/business/profesionales.model';
import {TIPOS,permisos} from '../../pk02-documental-solicitudes/business/solicitudes.model';
import {TYPES,MODES,SITUATIONS} from '../../pk02-documental-solicitudes/business/correspondencia.model';
import {DOCENTE,TIPOS_DOCENTES,ESTADOS_DOCENTES,NATURALEZAS_DOCENTES} from '../../pk03-administrativa-docente/business/docentes.model';
import {PERFIL,ESTADOS} from '../../pk03-administrativa-docente/business/profesionales.model';
import {POA,ESTADOS_POA} from '../../pk03-administrativa-docente/business/poa.model';
import {EVENTO,AMBIENTE,MODALIDADES} from '../../pk04-actividades-antecedentes/business/eventos.model';
import {TITULACION,INVESTIGACION,ESTADOS_TITULACION,MODALIDAD_ACADEMICA} from '../../pk04-actividades-antecedentes/business/antecedentes.model';
import {READ,TEXT_TYPES} from './institucional.model';
export const BUSCAR='CU24_BUSCAR_INFORMACION_BETA';
const decisiones=['PENDIENTE','ACEPTADO','RECHAZADO'];
type Config={leer:string;documentos:readonly string[];tipos?:readonly string[];tipoLibre?:boolean;estados?:readonly string[];modalidades?:readonly string[];gestion:boolean;periodo?:boolean;fechas:readonly string[]};
// Catálogo cerrado de ámbitos del incremento. No permite explorar tablas arbitrarias.
export const AMBITOS={
 correspondencia:{leer:'CU05_CONSULTAR_CORRESPONDENCIA_BETA',documentos:['CU05_DOCUMENTOS_CORRESPONDENCIA_BETA'],tipos:TYPES,estados:SITUATIONS,modalidades:MODES,gestion:true,fechas:['CORRESPONDENCIA']},
 especial:{leer:permisos('especial').leer,documentos:[permisos('especial').documentos],periodo:true,tipos:TIPOS.especial,estados:decisiones,modalidades:MODALIDAD_ACADEMICA,gestion:true,fechas:['RECEPCION']},
 tramite:{leer:permisos('tramite').leer,documentos:[permisos('tramite').documentos],periodo:true,tipos:TIPOS.tramite,estados:decisiones,modalidades:MODALIDAD_ACADEMICA,gestion:true,fechas:['RECEPCION']},
 docentes:{leer:DOCENTE.leer,documentos:[DOCENTE.documentos],periodo:true,tipos:TIPOS_DOCENTES,estados:ESTADOS_DOCENTES,modalidades:['PRESENCIAL','VIRTUAL','AMBAS'],gestion:true,fechas:['REFERENCIA']},
 profesionales:{leer:PERFIL.leer,documentos:[PERFIL.documentos],estados:ESTADOS,gestion:true,fechas:['RECEPCION']},
 poa:{leer:POA.leer,documentos:[POA.documentos,POA.presupuesto],gestion:true,fechas:[]},
 actividad:{leer:POA.leer,documentos:[POA.documentos],estados:[...ESTADOS_POA,'NO_DETERMINADO'],gestion:true,fechas:['INICIO_PREVISTO']},
 eventos:{leer:EVENTO.leer,documentos:[EVENTO.documentos],tipoLibre:true,modalidades:MODALIDADES,gestion:true,fechas:['INICIO_PREVISTO','INICIO_REAL']},
 ambientes:{leer:AMBIENTE.leer,documentos:[AMBIENTE.documentos],estados:decisiones,gestion:true,fechas:['INICIO_SOLICITADO']},
 titulacion:{leer:TITULACION.leer,documentos:[TITULACION.documentos],periodo:true,estados:ESTADOS_TITULACION,modalidades:MODALIDAD_ACADEMICA,gestion:true,fechas:['INICIO_PROCESO','TITULACION']},
 investigacion:{leer:INVESTIGACION.leer,documentos:[INVESTIGACION.documentos],gestion:true,fechas:['REALIZACION','PUBLICACION']},
 publicaciones:{leer:READ,documentos:[READ],tipos:TEXT_TYPES,estados:['PUBLICADA'],gestion:true,fechas:['PUBLICACION']},
} satisfies Record<string,Config>;
export type AmbitoBusqueda=keyof typeof AMBITOS;
export const ambitoValido=(x:unknown):x is AmbitoBusqueda=>typeof x==='string'&&Object.hasOwn(AMBITOS,x);
export const config=(k:AmbitoBusqueda):Config=>AMBITOS[k];
export const ambitosPermitidos=(p:readonly string[])=>p.includes(BUSCAR)?(Object.keys(AMBITOS) as AmbitoBusqueda[]).filter(k=>p.includes(config(k).leer)):[];
export const permiteDocumento=(k:AmbitoBusqueda,p:readonly string[])=>p.includes(BUSCAR)&&p.includes(config(k).leer)&&config(k).documentos.every(v=>p.includes(v));
export type FiltrosBusqueda={ambito:AmbitoBusqueda|'todos';q:string|null;tipo:string|null;estado:string|null;modalidad:string|null;gestion:number|null;periodo:string|null;desde:string|null;hasta:string|null;fechaBase:string|null;clase:'todos'|'registro'|'documento';pagina:number;naturalezaDocente?:string};
export function filtrosBusqueda(v:unknown):FiltrosBusqueda|null{
 if(!objeto(v)||Object.keys(v).some(k=>!['ambito','q','tipo','estado','modalidad','gestion','periodo','desde','hasta','fechaBase','clase','pagina','naturalezaDocente'].includes(k)))return null;
 const {ambito='todos',q='',tipo='',estado='',modalidad='',gestion='',periodo='',desde='',hasta='',fechaBase='',clase='todos',pagina='1',naturalezaDocente}=v;
 if(!(ambito==='todos'||ambitoValido(ambito))||!(clase==='todos'||clase==='registro'||clase==='documento')||typeof pagina!=='string'||!/^\d{1,3}$/.test(pagina)||+pagina<1||+pagina>500)return null;
 if(naturalezaDocente!==undefined&&(ambito!=='docentes'||clase!=='registro'||typeof naturalezaDocente!=='string'||!NATURALEZAS_DOCENTES.some(n=>n===naturalezaDocente)))return null;
 if(typeof q!=='string'||q!==''&&!texto(q,200)||typeof gestion!=='string'||gestion!==''&&!/^[1-9]\d{0,3}$/.test(gestion)||typeof desde!=='string'||desde!==''&&!fechaValida(desde)||typeof hasta!=='string'||hasta!==''&&!fechaValida(hasta)||desde&&hasta&&desde>hasta)return null;
 if(periodo!==''&&!idValido(periodo))return null;
 if([tipo,estado,modalidad,fechaBase].some(x=>typeof x!=='string'))return null;
 if(ambito==='todos'&&(tipo||estado||modalidad||gestion||periodo||desde||hasta||fechaBase))return null;
 const c=ambito==='todos'?null:config(ambito);
 if(c){if(tipo&&!(c.tipoLibre?texto(tipo,50):c.tipos?.includes(tipo as string))||estado&&!c.estados?.includes(estado as string)||modalidad&&!c.modalidades?.includes(modalidad as string)||gestion&&!c.gestion||periodo&&!c.periodo||fechaBase&&!c.fechas.includes(fechaBase as string)||((desde||hasta)&&!c.fechas.length)||((desde||hasta||gestion)&&c.fechas.length>1&&!fechaBase&&ambito!=='titulacion')||((desde||hasta)&&c.fechas.length>1&&!fechaBase))return null;}
 // Sin términos se exige un ámbito explícito; nunca una enumeración global vacía.
 if(!q.trim()&&ambito==='todos')return null;
 return {ambito,q:q.trim()||null,tipo:(tipo as string).trim()||null,estado:estado as string||null,modalidad:modalidad as string||null,gestion:gestion?+gestion:null,periodo:periodo||null,desde:desde||null,hasta:hasta||null,fechaBase:fechaBase as string||null,clase,pagina:+pagina,...(typeof naturalezaDocente==='string'?{naturalezaDocente}:{})};
}
export const referenciaValida=(k:unknown,id:unknown,archivo:unknown)=>ambitoValido(k)&&idValido(id)&&(archivo===null||idValido(archivo));
