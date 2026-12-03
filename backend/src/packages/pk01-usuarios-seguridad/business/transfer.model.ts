// Standalone validation compatible with native Node unit tests.
const roleId=(v:unknown):v is string=>typeof v==='string'&&/^[1-9]\d{0,18}$/.test(v)&&BigInt(v)<=9223372036854775807n;
const credencialValida=(v:unknown):v is string=>typeof v==='string'&&v.length>0&&Buffer.byteLength(v,'utf8')<=1024;
const objetoExacto=(v:Record<string,unknown>,keys:string[])=>Object.keys(v).length===keys.length&&keys.every(k=>Object.hasOwn(v,k));
const inviteEmail=(v:unknown):v is string=>typeof v==='string'&&v.length<=254&&!/[\p{Cc}\p{Cf}]/u.test(v)&&/^[^\s@]+@[^\s@]+\.[^\s@]+$/u.test(v.trim());
export function parseTransfer(body:unknown){
 if(!body||typeof body!=='object'||Array.isArray(body))return;
 const v=body as Record<string,unknown>;
 if(!roleId(v.id)||v.confirmar!==true||!credencialValida(v.actual))return;
 const base={id:v.id,actual:v.actual};
 if(v.operacion==='INICIAR'&&objetoExacto(v,['operacion','id','correo','actual','confirmar'])&&inviteEmail(v.correo))return {...base,operacion:v.operacion,correo:v.correo.trim().toLowerCase(),motivo:null};
 if((v.operacion==='ACEPTAR'||v.operacion==='RECHAZAR')&&objetoExacto(v,['operacion','id','actual','confirmar']))return {...base,operacion:v.operacion,correo:null,motivo:null};
 if(v.operacion==='CANCELAR'&&objetoExacto(v,['operacion','id','motivo','actual','confirmar'])&&typeof v.motivo==='string'&&v.motivo.trim()&&v.motivo.length<=1000&&!/[\p{Cc}\p{Cf}]/u.test(v.motivo))return {...base,operacion:v.operacion,correo:null,motivo:v.motivo.trim()};
}
export function transferRequiresDirector(operation:string){return operation==='INICIAR'||operation==='CANCELAR';}
