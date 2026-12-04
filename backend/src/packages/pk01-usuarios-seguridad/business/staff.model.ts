export const STAFF_WRITE='CU01_ADMINISTRAR_CUENTAS_BETA';
export const ROLE_WRITE='CU02_ADMINISTRAR_ROLES_BETA';
export type StaffSnapshot={identificador:string;estado:string;roles:string[]};
const plain=(v:unknown):v is Record<string,unknown>=>!!v&&typeof v==='object'&&!Array.isArray(v);
const exact=(v:Record<string,unknown>,keys:string[])=>Object.keys(v).length===keys.length&&keys.every(k=>Object.hasOwn(v,k));
export const staffId=(x:unknown):x is string=>typeof x==='string'&&/^[1-9]\d{0,18}$/.test(x)&&BigInt(x)<=9223372036854775807n;
export const identifier=(v:unknown):v is string=>typeof v==='string'&&v.length<=120&&v.trim().length>0&&!/[\p{Cc}\p{Cf}]/u.test(v);
const roleCode=(v:unknown):v is string=>typeof v==='string'&&/^[A-Z][A-Z0-9_]{0,49}$/.test(v);
const roles=(v:unknown):v is string[]=>Array.isArray(v)&&v.length<=100&&v.every(roleCode)&&new Set(v).size===v.length;
const states=['ACTIVA','INACTIVA','PENDIENTE_ACTIVACION'];
const snapshot=(v:unknown):v is StaffSnapshot=>plain(v)&&exact(v,['identificador','estado','roles'])&&identifier(v.identificador)&&typeof v.estado==='string'&&states.includes(v.estado)&&roles(v.roles);
export function canWriteStaff(p:{roles:readonly string[];permisos:readonly string[]},permission=STAFF_WRITE){return p.roles.includes('DIRECTOR')&&p.permisos.includes(permission);}
export function sameStaff(a:StaffSnapshot,b:StaffSnapshot){return a.identificador===b.identificador&&a.estado===b.estado&&a.roles.length===b.roles.length&&[...a.roles].sort().every((x,i)=>x===[...b.roles].sort()[i]);}
export type StaffChange={anterior:StaffSnapshot;accion:'IDENTIFICADOR';identificador:string}|{anterior:StaffSnapshot;accion:'ESTADO';estado:'ACTIVA'|'INACTIVA'}|{anterior:StaffSnapshot;accion:'ROLES';roles:string[]};
export function parseStaffChange(v:unknown):StaffChange|undefined {
 if(!plain(v)||v.confirmar!==true||!snapshot(v.anterior))return;
 const anterior=v.anterior;
 if(v.accion==='IDENTIFICADOR'&&exact(v,['anterior','accion','identificador','confirmar'])&&identifier(v.identificador)&&v.identificador.trim()!==anterior.identificador)return {anterior,accion:v.accion,identificador:v.identificador.trim()};
 if(v.accion==='ESTADO'&&exact(v,['anterior','accion','estado','confirmar'])&&(v.estado==='ACTIVA'||v.estado==='INACTIVA')&&((anterior.estado==='ACTIVA'&&v.estado==='INACTIVA')||(anterior.estado==='INACTIVA'&&v.estado==='ACTIVA')))return {anterior,accion:v.accion,estado:v.estado};
 if(v.accion==='ROLES'&&exact(v,['anterior','accion','roles','confirmar'])&&roles(v.roles)&&!v.roles.includes('DIRECTOR')&&v.roles.length>0&&(anterior.estado==='ACTIVA'||anterior.estado==='PENDIENTE_ACTIVACION')&&!sameStaff(anterior,{...anterior,roles:v.roles}))return {anterior,accion:v.accion,roles:v.roles};
}
export type StaffRole={codigo:string;nombre:string;protegido:boolean;estado:string;asistente?:boolean;soloAsistente?:boolean};
export function assignableRoles(ids:readonly string[],catalog:readonly StaffRole[]){return ids.length>0&&ids.every(id=>catalog.some(r=>r.codigo===id&&!r.protegido&&r.estado==='ACTIVO'&&r.codigo!=='DIRECTOR'));}

export const ASSISTANT_DEFAULT_ROLE='CFG_ASISTENTE_BETA';
// Solo al alta: nunca al login, recuperación, reactivación o edición de asignaciones.
export function initialStaffRoles(initial:string,catalog:readonly StaffRole[]):string[]|undefined {
 if(initial===ASSISTANT_DEFAULT_ROLE||!assignableRoles([initial],catalog))return;
 const grant=catalog.find(r=>r.codigo===ASSISTANT_DEFAULT_ROLE&&r.estado==='ACTIVO'&&!r.protegido&&r.soloAsistente===true);
 return grant?[initial,grant.codigo]:[initial];
}
