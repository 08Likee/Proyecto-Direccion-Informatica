// Separate from activation and password recovery: a verification does not change the password.
const objetoExacto=(v:unknown,keys:string[]):v is Record<string,unknown>=>!!v&&typeof v==='object'&&!Array.isArray(v)&&Object.keys(v).length===keys.length&&keys.every(k=>Object.hasOwn(v,k));
const inviteEmail=(v:unknown):v is string=>typeof v==='string'&&v.length<=254&&!/[\p{Cc}\p{Cf}]/u.test(v)&&/^[^\s@]+@[^\s@]+\.[^\s@]+$/u.test(v.trim());
const credencialValida=(v:unknown):v is string=>typeof v==='string'&&v.length>0&&Buffer.byteLength(v,'utf8')<=1024;
export const EMAIL_SECONDS=24*3600;
export const EMAIL_TOKEN='VERIFICACION_CORREO' as const;
export function parseEmailChange(v:unknown){
 if(!objetoExacto(v,['operacion','anterior','pendiente','correo','motivo','confirmar'])||v.confirmar!==true||!inviteEmail(v.anterior)||!(v.pendiente===null||inviteEmail(v.pendiente))||typeof v.motivo!=='string'||!v.motivo.trim()||v.motivo.length>500||/[\p{Cc}\p{Cf}]/u.test(v.motivo))return;
 const anterior=v.anterior.trim().toLowerCase(),pendiente=v.pendiente===null?null:v.pendiente.trim().toLowerCase(),motivo=v.motivo.trim();
 if(v.operacion==='CANCELAR'&&pendiente&&v.correo===null)return {operacion:'CANCELAR' as const,anterior,pendiente,correo:null,motivo};
 if(v.operacion==='SOLICITAR'&&inviteEmail(v.correo)&&v.correo.trim().toLowerCase()!==anterior)return {operacion:'SOLICITAR' as const,anterior,pendiente,correo:v.correo.trim().toLowerCase(),motivo};
}
export function parseEmailVerification(v:unknown){
 if(!objetoExacto(v,['token','correo','contrasena'])||typeof v.token!=='string'||! /^[A-Za-z0-9_-]{43}$/.test(v.token)||!inviteEmail(v.correo)||!credencialValida(v.contrasena))return;
 return {token:v.token,correo:v.correo.trim().toLowerCase(),contrasena:v.contrasena};
}
