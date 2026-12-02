// Pure validators; the server never accepts a password at staff creation.
export const invitationTypes=['ACTIVACION','RECUPERACION'] as const;
export type InvitationType=typeof invitationTypes[number];
export const invitationType=(v:unknown):v is InvitationType=>invitationTypes.some(t=>t===v);
const exact=(v:unknown,keys:string[]):v is Record<string,unknown>=>!!v&&typeof v==='object'&&!Array.isArray(v)&&Object.keys(v).length===keys.length&&keys.every(k=>Object.hasOwn(v,k));
const clean=(v:unknown,max:number):v is string=>typeof v==='string'&&v.length<=max&&v.trim().length>0&&!/[\p{Cc}\p{Cf}]/u.test(v);
export const inviteEmail=(v:unknown):v is string=>clean(v,254)&&/^[^\s@]+@[^\s@]+\.[^\s@]+$/u.test(v.trim());
export function parseNewStaff(v:unknown){
 if(!exact(v,['nombre','correo','identificador','rol','confirmar'])||v.confirmar!==true||!clean(v.nombre,120)||!/^\p{L}[\p{L}\p{M}]*(?:[ '\u2019-]\p{L}[\p{L}\p{M}]*)*$/u.test(v.nombre.trim())||!inviteEmail(v.correo)||!clean(v.identificador,120)||typeof v.rol!=='string'||! /^[A-Z][A-Z0-9_]{0,49}$/.test(v.rol)||v.rol==='DIRECTOR')return;
 return {nombre:v.nombre.trim(),correo:v.correo.trim().toLowerCase(),identificador:v.identificador.trim(),rol:v.rol};
}
export const confirmed=(v:unknown)=>exact(v,['confirmar'])&&v.confirmar===true;
export function parseRecovery(v:unknown){if(exact(v,['correo'])&&inviteEmail(v.correo))return v.correo.trim().toLowerCase();}
export function parseRedemption(v:unknown){
 if(!exact(v,['tipo','token','correo','contrasena','confirmacion'])||!invitationType(v.tipo)||typeof v.token!=='string'||! /^[A-Za-z0-9_-]{43}$/.test(v.token)||!inviteEmail(v.correo)||typeof v.contrasena!=='string'||v.contrasena!==v.confirmacion)return;
 return {tipo:v.tipo,token:v.token,correo:v.correo.trim().toLowerCase(),contrasena:v.contrasena};
}
export const invitationSeconds=(type:InvitationType)=>type==='ACTIVACION'?24*3600:30*60;
