export const VERSION_CONDICIONES='beta-r061b-1';
export type Aceptacion={id:string;version:string;fecha:string;audio:boolean};
export const tituloValido=(v:unknown):v is string=>typeof v==='string'&&v===v.trim()&&v.length>0&&v.length<=100&&!/[\x00-\x1f\x7f\u202a-\u202e\u2066-\u2069]/u.test(v);
export function aceptarDatos(v:unknown):{version:string;audio:boolean}|null{
 if(!v||typeof v!=='object'||Array.isArray(v))return null;
 const x=v as Record<string,unknown>;return Object.keys(x).sort().join(',')==='aceptar,audio,version'&&x.aceptar===true&&x.version===VERSION_CONDICIONES&&typeof x.audio==='boolean'?{version:x.version,audio:x.audio}:null;
}
export function tituloDatos(v:unknown):{titulo:string;anterior:string}|null{
 if(!v||typeof v!=='object'||Array.isArray(v))return null;const x=v as Record<string,unknown>;
 return Object.keys(x).sort().join(',')==='anterior,titulo'&&tituloValido(x.titulo)&&typeof x.anterior==='string'&&x.anterior.length<=1000?{titulo:x.titulo,anterior:x.anterior}:null;
}
