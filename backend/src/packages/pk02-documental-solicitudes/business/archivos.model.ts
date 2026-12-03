export const MAX_ARCHIVO=50_000_000;
export const MIME_ARCHIVOS=['application/pdf','image/png','image/jpeg'] as const;
export type MimeArchivo=typeof MIME_ARCHIVOS[number];
export type ArchivoEntrada={nombre:string;mime:MimeArchivo;bytes:Buffer};
export const REFERENCIA_BETA=/^beta-privado:[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/;
export const ARCHIVO_CORRESPONDENCIA='CU05_DOCUMENTOS_CORRESPONDENCIA_BETA';
export function nombreSeguro(v:unknown):v is string {
 return typeof v==='string'&&v===v.trim()&&v.length>0&&[...v].length<=160&&!/[\\/:*?"<>|\p{Cc}\p{Cf}]/u.test(v)&&!v.endsWith('.')&&v!=='.'&&v!=='..';
}
export function leerNombre(v:unknown){if(typeof v!=='string'||v.length>2000)return null;try{const n=decodeURIComponent(v);return nombreSeguro(n)?n:null;}catch{return null;}}
export function detectarArchivo(nombre:string,bytes:unknown):ArchivoEntrada|null {
 if(!nombreSeguro(nombre)||!Buffer.isBuffer(bytes)||bytes.length<12||bytes.length>MAX_ARCHIVO)return null;
 const ext=/\.([a-z]+)$/i.exec(nombre)?.[1].toLowerCase();
 let mime:MimeArchivo|undefined;
 if(ext==='pdf'&&/^%PDF-[12]\.[0-9]/.test(bytes.subarray(0,8).toString('ascii'))&&/%%EOF\s*$/.test(bytes.subarray(-1024).toString('latin1')))mime='application/pdf';
 if(ext==='png'&&bytes.subarray(0,8).equals(Buffer.from([137,80,78,71,13,10,26,10]))&&bytes.subarray(12,16).toString('ascii')==='IHDR'&&bytes.subarray(-12).equals(Buffer.from([0,0,0,0,73,69,78,68,174,66,96,130])))mime='image/png';
 if((ext==='jpg'||ext==='jpeg')&&bytes[0]===255&&bytes[1]===216&&bytes[2]===255&&bytes.at(-2)===255&&bytes.at(-1)===217)mime='image/jpeg';
 return mime?{nombre,mime,bytes}:null;
}
export function leerDatosAlta(v:unknown):unknown{if(typeof v!=='string'||v.length>6000)return null;try{return JSON.parse(decodeURIComponent(v));}catch{return null;}}
export function descargaNombre(nombre:string){return `attachment; filename="documento"; filename*=UTF-8''${encodeURIComponent(nombre).replace(/[!'()*]/g,c=>'%'+c.charCodeAt(0).toString(16).toUpperCase())}`;}
