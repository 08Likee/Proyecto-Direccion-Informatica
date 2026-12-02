export const ROLE_ADMIN_PERMISSION='CU02_ADMINISTRAR_ROLES_BETA';
export function canAdminRoles(p:{roles:readonly string[];permisos:readonly string[]}) {return p.roles.includes('DIRECTOR')&&p.permisos.includes(ROLE_ADMIN_PERMISSION);}
export const roleId=(x:unknown):x is string=>typeof x==='string'&&/^[1-9]\d{0,18}$/.test(x)&&BigInt(x)<=9223372036854775807n;
const plain=(v:unknown):v is Record<string,unknown>=>!!v&&typeof v==='object'&&!Array.isArray(v);
const exact=(v:Record<string,unknown>,keys:string[])=>Object.keys(v).length===keys.length&&keys.every(k=>Object.hasOwn(v,k));
export function permissionIds(x:unknown):string[]|undefined {
 if(!Array.isArray(x)||x.length>500||!x.every(roleId)||new Set(x).size!==x.length)return;
 return [...x].sort();
}
export function parseRoleCreate(v:unknown) {
 if(!plain(v)||!exact(v,['nombre','descripcion','permisos','confirmar'])||v.confirmar!==true||typeof v.nombre!=='string'||typeof v.descripcion!=='string')return;
 const nombre=v.nombre.trim(),descripcion=v.descripcion.trim(),permisos=permissionIds(v.permisos);
 if(!nombre||nombre.length>100||descripcion.length>2000||/[\p{Cc}\p{Cf}]/u.test(v.nombre+v.descripcion)||!permisos)return;
 return {nombre,descripcion,permisos};
}
export function parseRolePermissions(v:unknown){
 if(!plain(v)||!exact(v,['anteriores','permisos','confirmar'])||v.confirmar!==true)return;
 const anteriores=permissionIds(v.anteriores),permisos=permissionIds(v.permisos);
 if(!anteriores||!permisos)return;
 return {anteriores,permisos};
}
export function samePermissions(a:readonly string[],b:readonly string[]){const sorted=[...b].sort();return a.length===b.length&&[...a].sort().every((v,i)=>v===sorted[i]);}
export function allowedPermissions(ids:readonly string[],catalog:readonly {id:string;reservado:boolean;disponible:boolean}[]){return ids.every(id=>catalog.some(p=>p.id===id&&p.disponible&&!p.reservado));}
export function editableRole(r:{tipo:string;protegido:boolean;estado:string}){return r.tipo==='CONFIGURABLE'&&!r.protegido&&r.estado==='ACTIVO';}
