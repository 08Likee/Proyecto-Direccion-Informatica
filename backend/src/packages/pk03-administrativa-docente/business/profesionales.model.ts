import {createHash} from 'node:crypto';
export const PERFIL={leer:'CU13_CONSULTAR_PERFILES_BETA',crear:'CU13_REGISTRAR_PERFILES_BETA',editar:'CU13_MODIFICAR_PERFILES_BETA',documentos:'CU13_DOCUMENTOS_PERFILES_BETA'} as const;
export const ESTADOS=['VIGENTE','ARCHIVADO'] as const;
export const FUNCIONES=['CV','CARTA','RESPALDO'] as const;
export type Funcion=typeof FUNCIONES[number];
export type DatosPerfil={nombre:string;registro:string|null;cedula:string|null;correo:string|null;telefono:string|null;especialidad:string|null;fecha:string};
export type Perfil=Omit<DatosPerfil,'fecha'>&{id:string;fecha:string|null;estado:string};
export const objeto=(v:unknown):v is Record<string,unknown>=>!!v&&typeof v==='object'&&!Array.isArray(v);
export const exacto=(v:Record<string,unknown>,keys:string[])=>Object.keys(v).length===keys.length&&keys.every(k=>Object.hasOwn(v,k));
export const texto=(v:unknown,max:number):v is string=>typeof v==='string'&&v.trim().length>0&&[...v.trim()].length<=max&&!/[\p{Cc}\p{Cf}]/u.test(v);
export const idValido=(v:unknown):v is string=>typeof v==='string'&&/^[1-9]\d{0,18}$/.test(v)&&BigInt(v)<=9223372036854775807n;
export const fechaValida=(v:unknown):v is string=>typeof v==='string'&&/^\d{4}-\d{2}-\d{2}$/.test(v)&&!v.startsWith('0000')&&Number.isFinite(Date.parse(v+'T00:00:00Z'))&&new Date(v+'T00:00:00Z').toISOString().slice(0,10)===v;
const opcional=(v:unknown,max:number):v is string|null=>v===null||texto(v,max);
const normal=(v:string|null)=>v===null?null:v.trim();
export function datosPerfil(v:unknown):DatosPerfil|null{
 if(!objeto(v)||!exacto(v,['nombre','registro','cedula','correo','telefono','especialidad','fecha'])||!texto(v.nombre,120)||! /^[\p{L}][\p{L}\p{M}]*(?:[ '\u2019-][\p{L}][\p{L}\p{M}]*)*$/u.test(v.nombre.trim())||!opcional(v.registro,50)||!opcional(v.cedula,50)||!opcional(v.correo,254)||!opcional(v.telefono,30)||!opcional(v.especialidad,300)||!fechaValida(v.fecha))return null;
 if(v.correo!==null&&!/^[^\s@]+@[^\s@]+\.[^\s@]+$/u.test(v.correo.trim()))return null;
 if(v.telefono!==null&&(!/^\+?[0-9][0-9 ()-]*[0-9]$/.test(v.telefono.trim())||v.telefono.replace(/\D/g,'').length<6||v.telefono.replace(/\D/g,'').length>15))return null;
 if(v.correo===null&&v.telefono===null)return null;
 return {nombre:v.nombre.trim(),registro:normal(v.registro),cedula:normal(v.cedula),correo:normal(v.correo)?.toLowerCase()??null,telefono:normal(v.telefono),especialidad:normal(v.especialidad),fecha:v.fecha};
}
export const funcionValida=(v:unknown):v is Funcion=>typeof v==='string'&&(FUNCIONES as readonly string[]).includes(v);
export function filtros(v:unknown){if(!objeto(v)||Object.keys(v).some(k=>!['q','especialidad','estado','pagina'].includes(k)))return null;const {q='',especialidad='',estado='VIGENTE',pagina='1'}=v;if(typeof q!=='string'||(q!==''&&!texto(q,150))||typeof especialidad!=='string'||(especialidad!==''&&!texto(especialidad,150))||typeof estado!=='string'||!['VIGENTE','ARCHIVADO','TODOS'].includes(estado)||typeof pagina!=='string'||!/^\d{1,3}$/.test(pagina)||+pagina<1||+pagina>500)return null;return {q:q.trim(),especialidad:especialidad.trim(),estado,pagina:+pagina};}
export type Filtros=NonNullable<ReturnType<typeof filtros>>;
export type Coincidencia={id:string;nombre:string;registro:string|null;cedula:string|null;correo:string|null;telefono:string|null;estado:string|null;identidad:boolean};
// Token de revisión de una instantánea, no autorización ni credencial. Se recalcula dentro de la transacción.
export function sello(d:DatosPerfil,rows:readonly Coincidencia[],excluir:string|null){return createHash('sha256').update(JSON.stringify([d,excluir,[...rows].sort((a,b)=>a.id.localeCompare(b.id))])).digest('hex');}
export function version(p:Perfil){return createHash('sha256').update(JSON.stringify(p)).digest('hex');}
export const hashValido=(v:unknown):v is string=>typeof v==='string'&&/^[a-f0-9]{64}$/.test(v);
export function revision(v:unknown){if(!objeto(v)||!exacto(v,['sello','motivo','reutilizar'])||!hashValido(v.sello)||!(v.motivo===null||texto(v.motivo,500))||!(v.reutilizar===null||idValido(v.reutilizar)))return null;return {sello:v.sello,motivo:normal(v.motivo),reutilizar:v.reutilizar};}
export function revisionAdmitida(d:DatosPerfil,rows:Coincidencia[],r:NonNullable<ReturnType<typeof revision>>,excluir:string|null){
 if(rows.length>20||r.sello!==sello(d,rows,excluir)||rows.length>0&&!r.motivo)return false;
 const identidades=rows.filter(x=>x.identidad);
 if(identidades.length)return excluir===null&&identidades.length===1&&identidades[0].estado===null&&identidades[0].id===r.reutilizar&&identidades[0].nombre===d.nombre&&identidades[0].registro===d.registro&&identidades[0].cedula===d.cedula;
 return r.reutilizar===null;
}
export function respaldoFisico(v:unknown){if(!objeto(v)||!exacto(v,['nombre','referencia','funcion'])||!texto(v.nombre,160)||!texto(v.referencia,250)||!funcionValida(v.funcion))return null;return {nombre:v.nombre.trim(),referencia:v.referencia.trim(),funcion:v.funcion};}
