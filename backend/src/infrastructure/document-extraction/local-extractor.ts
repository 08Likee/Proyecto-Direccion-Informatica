import {spawn} from 'node:child_process';
import {resolve,join} from 'node:path';
import {mkdtemp,writeFile,rm} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {nombreSeguro,detectarArchivo} from '../../packages/pk02-documental-solicitudes/business/archivos.model';
export const MAX_IMPORTACION=10_000_000;
export const MAX_UNIDADES=500;
export const MAX_CELDAS=10_000;
const MAX_SALIDA=3_000_000;
const MAX_TEXTO=500_000;
export type Formato='DOCX'|'XLSX'|'PDF';
export type TipoCelda='TEXTO'|'NUMERO_ORIGINAL'|'NUMERO_ESTILO_NO_INTERPRETADO'|'FECHA_ORIGINAL'|'BOOLEANO_ORIGINAL'|'ERROR_ORIGINAL'|'FORMULA_NO_EVALUADA'|'VACIO';
export type Celda={ubicacion:string;valor:string|null;tipo:TipoCelda};
export type UnidadExtraida={ubicacion:string;celdas:Celda[]};
export type Extraccion={estado:'EXTRAIDO';formato:Formato;unidades:UnidadExtraida[];advertencias:string[]}|{estado:'NO_EXTRAIDO';codigo:string};
const tipos:readonly string[]=['TEXTO','NUMERO_ORIGINAL','NUMERO_ESTILO_NO_INTERPRETADO','FECHA_ORIGINAL','BOOLEANO_ORIGINAL','ERROR_ORIGINAL','FORMULA_NO_EVALUADA','VACIO'];
const avisos:readonly string[]=['IMAGEN_NO_EXTRAIDA','PARTES_WORD_NO_EXTRAIDAS','ESTRUCTURA_WORD_NO_EXTRAIDA','HOJA_OCULTA_INCLUIDA','FILA_OCULTA_INCLUIDA','CELDAS_COMBINADAS_NO_PROPAGADAS','SIN_TEXTO_EXTRAIBLE'];
const fallos:readonly string[]=['FORMATO_NO_ADMITIDO','LIMITE_DOCUMENTAL','CONTENIDO_NO_ADMITIDO','ESTRUCTURA_NO_ADMITIDA'];
const fail=(codigo:string):Extraccion=>({estado:'NO_EXTRAIDO',codigo});
export function formatoImportacion(nombre:unknown,bytes:unknown):Formato|null{
 if(!nombreSeguro(nombre)||!Buffer.isBuffer(bytes)||bytes.length<12||bytes.length>MAX_IMPORTACION)return null;
 const ext=/\.([a-z]+)$/i.exec(nombre)?.[1].toLowerCase();
 if(ext==='pdf')return detectarArchivo(nombre,bytes)?.mime==='application/pdf'?'PDF':null;
 if((ext==='docx'||ext==='xlsx')&&bytes.subarray(0,4).equals(Buffer.from([80,75,3,4])))return ext==='docx'?'DOCX':'XLSX';
 return null;
}
function record(x:unknown):x is Record<string,unknown>{return !!x&&typeof x==='object'&&!Array.isArray(x);}
function keys(x:Record<string,unknown>,k:string[]){return Object.keys(x).length===k.length&&k.every(v=>Object.hasOwn(x,v));}
function ubicacion(x:unknown):x is string{return typeof x==='string'&&x.length>0&&x.length<=250&&!/[\p{Cc}\p{Cf}]/u.test(x);}
// Treat the process output as untrusted; reject unexpected fields, types, or oversized output.
export function leerExtraccionOOXML(raw:string,formato:'DOCX'|'XLSX'):Extraccion{
 if(Buffer.byteLength(raw)>MAX_SALIDA)return fail('LIMITE_DOCUMENTAL');
 let v:unknown;try{v=JSON.parse(raw);}catch{return fail('RESPUESTA_EXTRACTOR_INVALIDA');}
 if(!record(v))return fail('RESPUESTA_EXTRACTOR_INVALIDA');
 if(v.estado==='NO_EXTRAIDO'&&keys(v,['estado','codigo'])&&typeof v.codigo==='string'&&fallos.includes(v.codigo))return fail(v.codigo);
 if(!keys(v,['estado','formato','unidades','advertencias'])||v.estado!=='EXTRAIDO'||v.formato!==formato||!Array.isArray(v.unidades)||v.unidades.length>MAX_UNIDADES||!Array.isArray(v.advertencias)||v.advertencias.length>avisos.length||!v.advertencias.every(a=>typeof a==='string'&&avisos.includes(a)))return fail('RESPUESTA_EXTRACTOR_INVALIDA');
 const unidades:UnidadExtraida[]=[];let c=0,t=0;const origins=new Set<string>();
 for(const u of v.unidades){if(!record(u)||!keys(u,['ubicacion','celdas'])||!ubicacion(u.ubicacion)||origins.has(u.ubicacion)||!Array.isArray(u.celdas)||u.celdas.length===0)return fail('RESPUESTA_EXTRACTOR_INVALIDA');origins.add(u.ubicacion);const cells:Celda[]=[];const seen=new Set<string>();
  for(const x of u.celdas){if(!record(x)||!keys(x,['ubicacion','valor','tipo'])||!ubicacion(x.ubicacion)||seen.has(x.ubicacion)||!(x.valor===null||typeof x.valor==='string'&&x.valor.length<=12000&&!x.valor.includes('\0'))||typeof x.tipo!=='string'||!tipos.includes(x.tipo))return fail('RESPUESTA_EXTRACTOR_INVALIDA');seen.add(x.ubicacion);c++;t+=x.valor?.length??0;if(c>MAX_CELDAS||t>MAX_TEXTO)return fail('LIMITE_DOCUMENTAL');cells.push({ubicacion:x.ubicacion,valor:x.valor,tipo:x.tipo as TipoCelda});}
  unidades.push({ubicacion:u.ubicacion,celdas:cells});}
 return {estado:'EXTRAIDO',formato,unidades,advertencias:[...new Set(v.advertencias as string[])]};
}
// Fixed local executable/arguments. No shell, arbitrary filenames, network provider or client-controlled command.
export function ejecutarExtractor(command:string,args:readonly string[],input:Buffer,timeoutMs=15_000,cwd?:string):Promise<{ok:true;output:string}|{ok:false;codigo:string}>{
 return new Promise(resolveResult=>{
  const env:NodeJS.ProcessEnv={};const allowed=['PATH','PATHEXT','SYSTEMROOT','WINDIR','TEMP','TMP','LOCALAPPDATA','USERPROFILE','HOME','LANG','LC_ALL'];for(const [key,value] of Object.entries(process.env))if(allowed.includes(key.toUpperCase()))env[key]=value;
  const child=spawn(command,[...args],{shell:false,windowsHide:true,stdio:['pipe','pipe','ignore'],env,cwd});let size=0,finished=false;let interruption:string|null=null;const chunks:Buffer[]=[];
  const done=(r:{ok:true;output:string}|{ok:false;codigo:string})=>{if(finished)return;finished=true;clearTimeout(timer);resolveResult(r);};
  // Wait for close before allowing callers to remove a temporary source (Windows locks files).
  const stop=(code:string)=>{if(interruption)return;interruption=code;child.kill('SIGKILL');};
  const timer=setTimeout(()=>stop('TIEMPO_EXTRACCION_AGOTADO'),timeoutMs);
  child.on('error',e=>{interruption??=(e as NodeJS.ErrnoException).code==='ENOENT'?'EXTRACTOR_NO_DISPONIBLE':'EXTRACCION_FALLIDA';});
  child.stdout.on('data',(b:Buffer)=>{if(finished||interruption)return;size+=b.length;if(size>MAX_SALIDA){stop('LIMITE_DOCUMENTAL');return;}chunks.push(b);});
  child.stdin.on('error',()=>{/* A closed input is reflected by process exit. */});
  child.on('close',code=>{if(finished)return;if(interruption){done({ok:false,codigo:interruption});return;}if(code!==0){done({ok:false,codigo:'EXTRACCION_FALLIDA'});return;}try{done({ok:true,output:new TextDecoder('utf-8',{fatal:true}).decode(Buffer.concat(chunks))});}catch{done({ok:false,codigo:'RESPUESTA_EXTRACTOR_INVALIDA'});}});
  child.stdin.end(input);
 });
}
export function leerPdfTexto(output:string):Extraccion{
 if(Buffer.byteLength(output)>MAX_SALIDA||output.length>MAX_TEXTO)return fail('LIMITE_DOCUMENTAL');
 const pages=output.split('\f');if(pages.at(-1)==='')pages.pop();if(pages.length>50)return fail('LIMITE_DOCUMENTAL');
 const unidades:UnidadExtraida[]=[];const advertencias:string[]=['PDF_TEXTO_NO_TABLA_ESTRUCTURADA'];
 pages.forEach((page,i)=>{const loc=`Página ${i+1}`;if(!page.trim()){if(!advertencias.includes('PAGINA_SIN_TEXTO_OCR_PENDIENTE'))advertencias.push('PAGINA_SIN_TEXTO_OCR_PENDIENTE');return;}const lines=page.split(/\r?\n/);lines.forEach((line,j)=>{if(line.trim()){const l=`${loc}, línea ${j+1}`;unidades.push({ubicacion:l,celdas:[{ubicacion:l,valor:line,tipo:'TEXTO'}]});}});});
 if(unidades.length>MAX_UNIDADES||unidades.some(u=>(u.celdas[0].valor??'').length>12000||(u.celdas[0].valor??'').includes('\0')))return fail('LIMITE_DOCUMENTAL');
 if(!unidades.length)advertencias.push('SIN_TEXTO_EXTRAIBLE');return {estado:'EXTRAIDO',formato:'PDF',unidades,advertencias};
}
// Xpdf does not document PDF input via stdin; both Xpdf and Poppler accept a local
// filename and stdout for text. Never use the uploaded name as a path. The private
// temporary directory inherits the OS user's ACL on Windows (0700 on Unix).
// Only the process adapter is injectable for isolated tests, never from HTTP.
export async function extraerPdfLocal(bytes:Buffer,run:typeof ejecutarExtractor=ejecutarExtractor):Promise<Extraccion>{
 if(formatoImportacion('source.pdf',bytes)!=='PDF')return fail('FORMATO_NO_ADMITIDO');
 let directory:string|undefined;let result:Extraccion=fail('EXTRACCION_FALLIDA');
 try{
  directory=await mkdtemp(join(tmpdir(),'di-pdf-'));
  await writeFile(join(directory,'source.pdf'),bytes,{flag:'wx',mode:0o600});
  const response=await run('pdftotext',['-layout','-enc','UTF-8','-f','1','-l','51','source.pdf','-'],Buffer.alloc(0),15_000,directory);
  result=response.ok?leerPdfTexto(response.output):fail(response.codigo);
 }catch{result=fail('EXTRACCION_FALLIDA');}
 finally{
  if(directory){try{await rm(directory,{recursive:true,force:true,maxRetries:3,retryDelay:100});}catch{result=fail('LIMPIEZA_TEMPORAL_FALLIDA');}}
 }
 return result;
}
export async function extraerDocumentoLocal(nombre:unknown,bytes:unknown):Promise<Extraccion>{
 const format=formatoImportacion(nombre,bytes);if(!format||!Buffer.isBuffer(bytes))return fail('FORMATO_NO_ADMITIDO');
 if(format==='PDF'){
  // Text only; no PDF JavaScript, forms, attachment execution, OCR or remote services.
  return extraerPdfLocal(bytes);
 }
 const script=resolve(__dirname,'../../../../scripts/extraer-documento-local.py');
 const args=process.platform==='win32'?['-3','-I',script,format.toLowerCase()]:['-I',script,format.toLowerCase()];
 const result=await ejecutarExtractor(process.platform==='win32'?'py':'python3',args,bytes);
 return result.ok?leerExtraccionOOXML(result.output,format):fail(result.codigo);
}
