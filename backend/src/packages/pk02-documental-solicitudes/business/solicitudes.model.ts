export const TIPOS={especial:['CASO_ESPECIAL'],tramite:['CAMBIO_CARRERA','CARRERA_PARALELA','CAMBIO_RESIDENCIA','EXENCION']} as const;
export type Categoria=keyof typeof TIPOS;
export const categoria=(x:unknown):x is Categoria=>x==='especial'||x==='tramite';
export const permisos=(c:Categoria)=>{const p=c==='especial'?'CASOS':'TRAMITES';return {leer:`SOL_${p}_CONSULTAR_BETA`,registrar:`SOL_${p}_REGISTRAR_BETA`,corregir:`SOL_${p}_CORREGIR_BETA`,resolver:`SOL_${p}_RESOLVER_BETA`,documentos:`SOL_${p}_DOCUMENTOS_BETA`};};
export const idValido=(v:unknown):v is string=>typeof v==='string'&&/^[1-9][0-9]{0,18}$/.test(v)&&BigInt(v)<=9223372036854775807n;
export const fechaValida=(v:unknown):v is string=>typeof v==='string'&&/^\d{4}-\d{2}-\d{2}$/.test(v)&&!v.startsWith('0000')&&Number.isFinite(Date.parse(v+'T00:00:00Z'))&&new Date(v+'T00:00:00Z').toISOString().slice(0,10)===v;
const obj=(v:unknown):v is Record<string,unknown>=>!!v&&typeof v==='object'&&!Array.isArray(v);
const exact=(v:Record<string,unknown>,keys:string[])=>Object.keys(v).length===keys.length&&keys.every(k=>Object.hasOwn(v,k));
const txt=(v:unknown,max:number):v is string=>typeof v==='string'&&v.trim().length>0&&[...v.trim()].length<=max&&!/\p{Cc}/u.test(v);
const name=(v:unknown):v is string=>txt(v,120)&&/^[\p{L}][\p{L}\p{M}]*(?:[ '\u2019-][\p{L}][\p{L}\p{M}]*)*$/u.test(v.trim());
const tipo=(c:Categoria,v:unknown):v is string=>typeof v==='string'&&(TIPOS[c] as readonly string[]).includes(v);
const modo=(v:unknown):v is string=>v==='PRESENCIAL'||v==='VIRTUAL';
const estado=(v:unknown):v is string=>v==='PENDIENTE'||v==='ACEPTADO'||v==='RECHAZADO';
export function datos(c:Categoria,v:unknown){if(!obj(v)||!exact(v,['tipo','registro','nombre','fecha','modalidad','periodo'])||!tipo(c,v.tipo)||!txt(v.registro,50)||!name(v.nombre)||!fechaValida(v.fecha)||!modo(v.modalidad)||!idValido(v.periodo))return null;return {tipo:v.tipo,registro:v.registro.trim(),nombre:v.nombre.trim(),fecha:v.fecha,modalidad:v.modalidad,periodo:v.periodo};}
export type Datos=NonNullable<ReturnType<typeof datos>>;
// Revisión de coincidencias: el servidor compara la instantánea completa antes de escribir.
export type Coincidencia={id:string;fecha:string;modalidad:string;estado:string};
export type RevisionCoincidencias={coincidencias:Coincidencia[];motivo:string};
export function revisionCoincidencias(v:unknown):RevisionCoincidencias|null {
 if(!obj(v)||!exact(v,['coincidencias','motivo'])||!txt(v.motivo,300)||!Array.isArray(v.coincidencias)||v.coincidencias.length<1||v.coincidencias.length>20)return null;
 const rows:Coincidencia[]=[];for(const row of v.coincidencias){if(!obj(row)||!exact(row,['id','fecha','modalidad','estado'])||!idValido(row.id)||!fechaValida(row.fecha)||!modo(row.modalidad)||!estado(row.estado))return null;rows.push({id:row.id,fecha:row.fecha,modalidad:row.modalidad,estado:row.estado});}
 if(new Set(rows.map(r=>r.id)).size!==rows.length)return null;return {coincidencias:rows,motivo:v.motivo.trim()};
}
export function revisionVigente(rows:readonly Coincidencia[],review:RevisionCoincidencias|null){
 if(!rows.length)return review===null;
 return !!review&&rows.length<=20&&rows.length===review.coincidencias.length&&rows.every(r=>review.coincidencias.some(x=>x.id===r.id&&x.fecha===r.fecha&&x.modalidad===r.modalidad&&x.estado===r.estado));
}
// Conserva compatibilidad con los contratos sin coincidencias de los avances previos.
export function separarRevision(v:unknown){
 if(!obj(v))return null;const {revision,...base}=v;const parsed=revision===undefined?null:revisionCoincidencias(revision);if(revision!==undefined&&!parsed)return null;return {base,revision:parsed};
}
export function alta(c:Categoria,v:unknown){if(!obj(v)||!exact(v,['datos','respaldo','confirmado'])||v.confirmado!==true)return null;const d=datos(c,v.datos);if(!d||!obj(v.respaldo)||!exact(v.respaldo,['nombre','referencia'])||!txt(v.respaldo.nombre,160)||!txt(v.respaldo.referencia,250))return null;return {datos:d,respaldo:{nombre:v.respaldo.nombre.trim(),referencia:v.respaldo.referencia.trim()}};}
export function correccion(c:Categoria,v:unknown){if(!obj(v)||!exact(v,['anterior','datos','motivo','confirmado'])||v.confirmado!==true||!txt(v.motivo,500))return null;const a=datos(c,v.anterior),d=datos(c,v.datos);return a&&d?{anterior:a,datos:d,motivo:v.motivo.trim()}:null;}
export function mismosDatos(a:Datos,b:Datos){return (Object.keys(a) as (keyof Datos)[]).every(k=>a[k]===b[k]);}
export function decision(c:Categoria,v:unknown){if(!obj(v)||!exact(v,['anterior','resultado','fundamento','respaldo','revisado','confirmado',...(Object.hasOwn(v,'referenciaRequisitos')?['referenciaRequisitos']:[])])||v.confirmado!==true||v.revisado!==true||typeof v.resultado!=='string'||!['ACEPTADO','RECHAZADO'].includes(v.resultado)||!txt(v.fundamento,2000)||!idValido(v.respaldo))return null;const a=datos(c,v.anterior);const referencia=v.referenciaRequisitos;
 if(referencia!==undefined&&(c!=='tramite'||!txt(referencia,250)))return null;
 if(c==='tramite'&&v.resultado==='ACEPTADO'&&!txt(referencia,250))return null;
 return a?{anterior:a,resultado:String(v.resultado),fundamento:v.fundamento.trim(),respaldo:v.respaldo,referenciaRequisitos:typeof referencia==='string'?referencia.trim():null}:null;}
export function filtros(c:Categoria,v:unknown){if(!obj(v)||Object.keys(v).some(k=>!['tipo','registro','periodo','modalidad','estado','desde','hasta','pagina'].includes(k)))return null;const p=v.pagina??'1';if(typeof p!=='string'||!/^\d{1,3}$/.test(p)||+p<1||+p>500)return null;if((v.tipo!==undefined&&!tipo(c,v.tipo))||(v.registro!==undefined&&!txt(v.registro,50))||(v.periodo!==undefined&&!idValido(v.periodo))||(v.modalidad!==undefined&&!modo(v.modalidad))||(v.estado!==undefined&&!estado(v.estado))||(v.desde!==undefined&&!fechaValida(v.desde))||(v.hasta!==undefined&&!fechaValida(v.hasta))||(typeof v.desde==='string'&&typeof v.hasta==='string'&&v.desde>v.hasta))return null;return {tipo:v.tipo??null,registro:typeof v.registro==='string'?v.registro.trim():null,periodo:v.periodo??null,modalidad:v.modalidad??null,estado:v.estado??null,desde:v.desde??null,hasta:v.hasta??null,pagina:+p};}
export type Filtros=NonNullable<ReturnType<typeof filtros>>;
export function puedeResolver(p:{roles:readonly string[];permisos:readonly string[]},c:Categoria){const r=permisos(c);return p.roles.includes('DIRECTOR')&&[r.leer,r.resolver,r.documentos].every(x=>p.permisos.includes(x));}
