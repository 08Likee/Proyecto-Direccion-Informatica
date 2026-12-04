import {exacto,fechaValida,hashValido,idValido,objeto,texto} from '../../pk03-administrativa-docente/business/profesionales.model';
import {horaBolivia,versionRegistro} from './eventos.model';
export type Ambito='titulacion'|'investigacion';
export const TITULACION={leer:'CU16_CONSULTAR_TITULACION_BETA',gestionar:'CU16_GESTIONAR_TITULACION_BETA',documentos:'CU16_DOCUMENTOS_TITULACION_BETA'} as const;
export const INVESTIGACION={leer:'CU17_CONSULTAR_INVESTIGACION_BETA',gestionar:'CU17_GESTIONAR_INVESTIGACION_BETA',documentos:'CU17_DOCUMENTOS_INVESTIGACION_BETA'} as const;
export const permisos=(k:Ambito)=>k==='titulacion'?TITULACION:INVESTIGACION;
export const ESTADOS_TITULACION=['EN_PROCESO','TITULADO'] as const;
// RN-11: individual, no se duplica la persona ni se atribuye AMBAS por inferencia.
export const MODALIDAD_ACADEMICA=['PRESENCIAL','VIRTUAL'] as const;
export const MODALIDADES_TITULACION=['Proyecto de grado','Tesis','Trabajo dirigido','Diplomado','Excelencia','Buen rendimiento'] as const;
export const FUNCIONES_TITULACION=['RESPALDO','CONSTANCIA_OFICIAL'] as const;
export const FUNCIONES_INVESTIGACION=['RESPALDO'] as const;
export const funciones=(k:Ambito)=>k==='titulacion'?FUNCIONES_TITULACION:FUNCIONES_INVESTIGACION;
export type Titulacion={registro:string;nombre:string;plan:string;modalidadAcademica:string;modalidadTitulacion:string|null;estado:string;gestion:number;periodo?:string|null;inicio:string|null;titulacion:string|null};
export type Autor={nombre:string|null;referencia:string|null};
export type Investigacion={titulo:string;autores:Autor[];realizacion:string|null;publicacion:string|null;descripcion:string|null};
export type Datos=Titulacion|Investigacion;
const persona=(v:unknown):v is string=>texto(v,120)&&/^[\p{L}][\p{L}\p{M}]*(?:[ '\u2019.-][\p{L}][\p{L}\p{M}]*)*\.?$/u.test(v.trim());
const opcional=(v:unknown,max:number):v is string|null=>v===null||texto(v,max);
const normal=(v:string|null)=>v===null?null:v.trim();
const fecha=(v:unknown,hoy:string):v is string|null=>v===null||fechaValida(v)&&v<=hoy;
const gestion=(v:unknown):v is number=>typeof v==='number'&&Number.isInteger(v)&&v>=1000&&v<=9999;
// R03: catálogo confirmado por el usuario; dato histórico desconocido sigue admitido.
// Clientes anteriores pueden omitir periodo únicamente para registros sin periodo.
export function datosTitulacion(v:unknown,catalogo:readonly string[]=[],hoy=horaBolivia(new Date()).slice(0,10)):Titulacion|null{
 if(!objeto(v)||!exacto(v,['registro','nombre','plan','modalidadAcademica','modalidadTitulacion','estado','gestion','inicio','titulacion',...('periodo' in v?['periodo']:[])])||('periodo' in v&&v.periodo!==null&&!idValido(v.periodo))||!texto(v.registro,50)||!persona(v.nombre)||!idValido(v.plan)||typeof v.modalidadAcademica!=='string'||!(MODALIDAD_ACADEMICA as readonly string[]).includes(v.modalidadAcademica)||!(v.modalidadTitulacion===null||texto(v.modalidadTitulacion,50)&&catalogo.includes(v.modalidadTitulacion))||typeof v.estado!=='string'||!(ESTADOS_TITULACION as readonly string[]).includes(v.estado)||!gestion(v.gestion)||v.gestion>Number(hoy.slice(0,4))||!fecha(v.inicio,hoy)||!fecha(v.titulacion,hoy))return null;
 if(v.estado==='TITULADO'?!v.titulacion||Number(v.titulacion.slice(0,4))!==v.gestion:v.titulacion!==null)return null;
 if(v.inicio&&v.titulacion&&v.inicio>v.titulacion)return null;
 return {registro:v.registro.trim(),nombre:v.nombre.trim(),plan:v.plan,modalidadAcademica:v.modalidadAcademica,modalidadTitulacion:v.modalidadTitulacion,estado:v.estado,gestion:v.gestion,...('periodo' in v?{periodo:v.periodo as string|null}:{}),inicio:v.inicio,titulacion:v.titulacion};
}
export function datosInvestigacion(v:unknown,hoy=horaBolivia(new Date()).slice(0,10)):Investigacion|null{
 if(!objeto(v)||!exacto(v,['titulo','autores','realizacion','publicacion','descripcion'])||!texto(v.titulo,500)||!Array.isArray(v.autores)||v.autores.length<1||v.autores.length>50||!fecha(v.realizacion,hoy)||!fecha(v.publicacion,hoy)||!v.realizacion&&!v.publicacion||!opcional(v.descripcion,3000))return null;
 // No se deduce la fecha faltante ni se presupone un orden publicación/realización.
 const autores:Autor[]=[];
 for(const a of v.autores){if(!objeto(a)||!exacto(a,['nombre','referencia'])||!(a.nombre===null||persona(a.nombre))||!opcional(a.referencia,250)||a.nombre===null&&a.referencia===null)return null;autores.push({nombre:normal(a.nombre),referencia:normal(a.referencia)});}
 const claves=autores.map(a=>JSON.stringify([a.nombre?.toLocaleLowerCase('es')??null,a.referencia?.toLocaleLowerCase('es')??null]));if(new Set(claves).size!==claves.length)return null;
 return {titulo:v.titulo.trim(),autores,realizacion:v.realizacion,publicacion:v.publicacion,descripcion:normal(v.descripcion)};
}
export function filtrosAntecedentes(k:Ambito,v:unknown,catalogo:readonly string[]=[]){
 if(!objeto(v))return null;
 const allowed=k==='titulacion'?['registro','q','gestion','plan','modalidadAcademica','modalidadTitulacion','estado','periodo','pagina']:['q','autor','gestion','fechaBase','pagina'];if(Object.keys(v).some(x=>!allowed.includes(x)))return null;
 const leer=(x:string,max:number)=>v[x]===undefined||v[x]===''?null:texto(v[x],max)?v[x].trim():undefined;
 const q=leer('q',150),registro=leer('registro',50),autor=leer('autor',150),g=leer('gestion',4),plan=leer('plan',19),ma=leer('modalidadAcademica',30),mt=leer('modalidadTitulacion',50),estado=leer('estado',20),base=leer('fechaBase',20),periodo=leer('periodo',19),p=v.pagina??'1';
 if([q,registro,autor,g,plan,ma,mt,estado,base,periodo].some(x=>x===undefined)||g&&!/^[1-9]\d{3}$/.test(g)||periodo&&!idValido(periodo)||plan&&!idValido(plan)||ma&&!(MODALIDAD_ACADEMICA as readonly string[]).includes(ma)||mt&&!catalogo.includes(mt)||estado&&!(ESTADOS_TITULACION as readonly string[]).includes(estado)||base&&!['REALIZACION','PUBLICACION'].includes(base)||k==='investigacion'&&g&&!base||typeof p!=='string'||!/^\d{1,3}$/.test(p)||+p<1||+p>500)return null;
 return {q:q??null,registro:registro??null,autor:autor??null,gestion:g?Number(g):null,plan:plan??null,modalidadAcademica:ma??null,modalidadTitulacion:mt??null,estado:estado??null,fechaBase:base??null,periodo:periodo??null,pagina:+p};
}
export type Coincidencia={id:string;etiqueta:string;identidad:boolean};
export function selloAntecedente(k:Ambito,d:Datos,rows:readonly Coincidencia[],excluir:string|null,identidad:unknown=null){return versionRegistro({k,d,rows:[...rows].sort((a,b)=>a.id.localeCompare(b.id)),excluir,identidad});}
export function revisionAntecedente(k:Ambito,d:Datos,rows:readonly Coincidencia[],excluir:string|null,sello:unknown,motivo:unknown,identidad:unknown=null){return hashValido(sello)&&sello===selloAntecedente(k,d,rows,excluir,identidad)&&rows.length<=20&&!rows.some(x=>x.identidad)&&(rows.length===0||texto(motivo,500));}
