const idValid=(v:unknown):v is string=>typeof v==='string'&&/^[1-9]\d{0,18}$/.test(v)&&BigInt(v)<=9223372036854775807n;
export const REUSE_PERMISSION='CU05_REUTILIZAR_ARCHIVO_BETA';
export function reuseRequest(value:unknown,destination:unknown){
 if(!idValid(destination)||!value||typeof value!=='object'||Array.isArray(value))return null;
 const v=value as Record<string,unknown>;
 if(Object.keys(v).length!==4||!['origen','archivo','motivo','confirmado'].every(k=>Object.hasOwn(v,k)))return null;
 if(!idValid(v.origen)||v.origen===destination||!idValid(v.archivo)||v.confirmado!==true||typeof v.motivo!=='string'||!v.motivo.trim()||[...v.motivo.trim()].length>500||/\p{Cc}/u.test(v.motivo))return null;
 return {origen:v.origen,archivo:v.archivo,motivo:v.motivo.trim()};
}
