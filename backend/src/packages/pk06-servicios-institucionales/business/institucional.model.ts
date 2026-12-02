export const NOTICE='AVISOS_PROPIOS_BETA', READ='PUBLICACIONES_CONSULTAR_BETA', PREPARE='PUBLICACIONES_PREPARAR_BETA', AUTHORIZE='PUBLICACIONES_AUTORIZAR_BETA';
export const TEXT_TYPES=['COMUNICADO','CRONOGRAMA','EVENTO','TALLER'] as const;
export type Draft={tipo:string;titulo:string;contenido:string};
export function validId(v:unknown):v is string{return typeof v==='string'&&/^[1-9][0-9]{0,18}$/.test(v)&&BigInt(v)<=9223372036854775807n;}
function record(v:unknown):v is Record<string,unknown>{return !!v&&typeof v==='object'&&!Array.isArray(v);}
function exact(v:unknown,keys:string[]):v is Record<string,unknown>{return record(v)&&Object.keys(v).length===keys.length&&keys.every(k=>Object.hasOwn(v,k));}
function text(v:unknown,max:number,multiline=false):v is string{return typeof v==='string'&&v.trim().length>0&&[...v].length<=max&&!(multiline?/[^\P{Cc}\n\r\t]/u:/\p{Cc}/u).test(v);}
export function draft(v:unknown):Draft|null{if(!exact(v,['tipo','titulo','contenido'])||typeof v.tipo!=='string'||!(TEXT_TYPES as readonly string[]).includes(v.tipo)||!text(v.titulo,200)||!text(v.contenido,12000,true))return null;return {tipo:v.tipo,titulo:v.titulo.trim(),contenido:v.contenido.trim()};}
export function revision(v:unknown):v is number{return typeof v==='number'&&Number.isSafeInteger(v)&&v>=1&&v<2147483647;}
export function newDraft(v:unknown){if(!exact(v,['datos','confirmado'])||v.confirmado!==true)return null;return draft(v.datos);}
export function editDraft(v:unknown){if(!exact(v,['datos','revision','confirmado'])||v.confirmado!==true||!revision(v.revision))return null;const d=draft(v.datos);return d?{datos:d,revision:v.revision}:null;}
export function approval(v:unknown){if(!exact(v,['revision','confirmado'])||v.confirmado!==true||!revision(v.revision))return null;return {revision:v.revision};}
export function listFilter(v:unknown,notices:boolean){if(!record(v)||Object.keys(v).some(k=>!['pagina',...(notices?['filtro']:[])].includes(k)))return null;const p=v.pagina??'1',f=v.filtro??'todos';if(typeof p!=='string'||!/^[1-9][0-9]{0,2}$/.test(p)||Number(p)>500||typeof f!=='string'||!['todos','nuevos','leidos'].includes(f))return null;return {pagina:Number(p),filtro:f};}
export function mark(v:unknown){return exact(v,['leido'])&&typeof v.leido==='boolean'?{leido:v.leido}:null;}
export function editable(r:{tipo:string;estado:string;revision:number;soloTexto:boolean},expected:number,state:string){return r.soloTexto&&(TEXT_TYPES as readonly string[]).includes(r.tipo)&&r.estado===state&&r.revision===expected;}
