import {createHash} from 'node:crypto';
import type {Extraccion,UnidadExtraida} from '../../../infrastructure/document-extraction/local-extractor';
import type {Idioma} from './asistente.model';
export const MAX_DOCUMENTOS_CHAT=5,MAX_FILAS_ANALISIS=100;
export type Seleccion={operacion:'LEER'}|{operacion:'ESTADISTICAS';hoja:string;columna:string;desde:number;hasta:number;columnaAsociada?:string};
const columnaValida=(x:unknown):x is string=>typeof x==='string'&&/^[A-Z]{1,3}$/.test(x)&&[...x].reduce((n,c)=>n*26+c.charCodeAt(0)-64,0)<=16384;
const decimal=/^-?\d{1,20}(?:\.\d{1,12})?$/;
const scale=10n**12n;
const asInt=(v:string)=>{const [a,b='']=v.replace(/^-/,'').split('.');return (v.startsWith('-')?-1n:1n)*(BigInt(a)*scale+BigInt(b.padEnd(12,'0')));};
const format=(v:bigint,digits=12)=>{const d=10n**BigInt(digits),a=v<0n?-v:v;const rest=(a%d).toString().padStart(digits,'0').replace(/0+$/,'');return (v<0n?'-':'')+(a/d).toString()+(rest?'.'+rest:'');};
export function seleccion(v:unknown):Seleccion|null{
 if(!v||typeof v!=='object'||Array.isArray(v))return null;const x=v as Record<string,unknown>,keys=Object.keys(x).sort().join(',');
 if(x.operacion==='LEER'&&keys==='operacion')return {operacion:'LEER'};
 if(x.operacion!=='ESTADISTICAS'||!['columna,desde,hasta,hoja,operacion','columna,columnaAsociada,desde,hasta,hoja,operacion'].includes(keys)||typeof x.hoja!=='string'||!x.hoja.trim()||x.hoja.length>31||/[\p{Cc}\p{Cf}]/u.test(x.hoja)||!columnaValida(x.columna)||(x.columnaAsociada!==undefined&&(!columnaValida(x.columnaAsociada)||x.columnaAsociada===x.columna))||typeof x.desde!=='number'||typeof x.hasta!=='number'||!Number.isInteger(x.desde)||!Number.isInteger(x.hasta)||x.desde<1||x.hasta>1048576||x.hasta<x.desde||x.hasta-x.desde+1>MAX_FILAS_ANALISIS)return null;
 return {operacion:'ESTADISTICAS',hoja:x.hoja,columna:x.columna,desde:x.desde,hasta:x.hasta,...(x.columnaAsociada!==undefined?{columnaAsociada:x.columnaAsociada as string}:{})};
}
export function analizar(e:Extraccion,s:Seleccion){
 if(e.estado!=='EXTRAIDO')return null;
 if(s.operacion==='LEER')return {operacion:s.operacion,formato:e.formato,advertencias:e.advertencias,unidades:e.unidades.length,fragmentos:e.unidades.slice(0,20).map(u=>({ubicacion:u.ubicacion,celdas:u.celdas.slice(0,10).map(c=>({...c,valor:c.valor?.slice(0,300)??null}))})),limitado:e.unidades.length>20||e.unidades.some(u=>u.celdas.length>10||u.celdas.some(c=>(c.valor?.length??0)>300))} as const;
 if(e.formato!=='XLSX')return null;
 const prefix=`Hoja ${s.hoja}, fila `,rows=new Map<number,UnidadExtraida>();for(const u of e.unidades){if(u.ubicacion.startsWith(prefix)){const row=u.ubicacion.slice(prefix.length);if(/^[1-9]\d*$/.test(row))rows.set(Number(row),u);}}
 if(!rows.size)return null;
 const usadas:{ubicacion:string;valor:string}[]=[],excluidas:{ubicacion:string;motivo:string}[]=[];let sum=0n,min:bigint|null=null,max:bigint|null=null;
 for(let row=s.desde;row<=s.hasta;row++){const ubicacion=`Hoja ${s.hoja}, celda ${s.columna}${row}`,c=rows.get(row)?.celdas.find(c=>c.ubicacion===ubicacion);if(!c||c.tipo==='VACIO'){excluidas.push({ubicacion,motivo:'VACIO_O_AUSENTE'});continue;}if(c.tipo!=='NUMERO_ORIGINAL'||c.valor===null||!decimal.test(c.valor)){excluidas.push({ubicacion,motivo:c.tipo==='NUMERO_ORIGINAL'?'DECIMAL_NO_ADMITIDO':c.tipo});continue;}const n=asInt(c.valor);sum+=n;min=min===null||n<min?n:min;max=max===null||n>max?n:max;usadas.push({ubicacion,valor:c.valor});}
 const n=BigInt(usadas.length);let average:string|null=null;if(n){const denominator=n*10n**6n;const abs=sum<0n?-sum:sum;const rounded=(abs+denominator/2n)/denominator;average=format(sum<0n?-rounded:rounded,6);}
 const extremos=(target:bigint|null)=>target===null?[]:usadas.filter(c=>asInt(c.valor)===target).map(c=>{const row=Number(c.ubicacion.slice(`Hoja ${s.hoja}, celda ${s.columna}`.length));const ubicacionAsociada=s.columnaAsociada?`Hoja ${s.hoja}, celda ${s.columnaAsociada}${row}`:null;const ref=ubicacionAsociada?rows.get(row)?.celdas.find(x=>x.ubicacion===ubicacionAsociada):undefined;const asociado=ref&&['TEXTO','NUMERO_ORIGINAL'].includes(ref.tipo)&&ref.valor!==null&&ref.valor.trim()&&ref.valor.length<=300?ref.valor:null;return {...c,ubicacionAsociada,asociado};});
 return {operacion:s.operacion,formato:e.formato,advertencias:e.advertencias,seleccion:s,usadas,excluidas,cantidad:usadas.length,suma:n?format(sum):null,minimo:min===null?null:format(min),maximo:max===null?null:format(max),promedio:average,maximos:extremos(max),minimos:extremos(min)} as const;
}
export type Analisis=NonNullable<ReturnType<typeof analizar>>;
export const selloAnalisis=(nombre:string,hash:string,version:number,s:Seleccion,r:Analisis,idioma:Idioma)=>createHash('sha256').update(JSON.stringify(['CU31_DOCUMENTAL_V1',nombre,hash,version,s,r,idioma])).digest('hex');
export function textoAnalisis(nombre:string,r:Analisis,i:Idioma){const es=i==='es',f=(a:string,b:string)=>es?a:b;const head=[f('Análisis documental convencional, sin IA. No se importó información.','Conventional document analysis, without AI. No information was imported.'),`${f('Archivo','File')}: ${nombre}`,`${f('Advertencias de extracción','Extraction warnings')}: ${r.advertencias.join(', ')||f('ninguna registrada','none recorded')}`];
 if(r.operacion==='LEER')return [...head,`${f('Unidades extraídas','Extracted units')}: ${r.unidades}. ${f('Vista parcial, no es un resumen semántico.','Partial view, not a semantic summary.')}`,...r.fragmentos.flatMap(u=>u.celdas.map(c=>`${c.ubicacion} [${c.tipo}]: ${c.valor??f('(vacío)','(empty)')}`))].join('\n');
 return [...head,`${r.seleccion.hoja} · ${r.seleccion.columna}${r.seleccion.desde}:${r.seleccion.columna}${r.seleccion.hasta}`,f('Valores numéricos originales sin formato interpretado; promedio redondeado a 6 decimales. No se imputan datos.','Original numeric values without interpreted formatting; mean rounded to 6 decimals. No imputation.'),`${f('Cantidad válida','Valid count')}: ${r.cantidad}; ${f('suma','sum')}: ${r.suma??'—'}; ${f('mínimo','min')}: ${r.minimo??'—'}; ${f('máximo','max')}: ${r.maximo??'—'}; ${f('promedio','mean')}: ${r.promedio??'—'}`,...([['Máximos','Maxima',r.maximos],['Mínimos','Minima',r.minimos]] as const).flatMap(([esLabel,enLabel,values])=>[f(esLabel,enLabel)+':',...values.map(v=>`${v.ubicacion}: ${v.valor}${v.ubicacionAsociada?` · ${v.ubicacionAsociada}: ${v.asociado??f('sin asociación verificable','no verifiable association')}`:''}`)]),f('Celdas utilizadas','Cells used')+':',...r.usadas.map(c=>`${c.ubicacion}: ${c.valor}`),f('Celdas excluidas','Excluded cells')+':',...r.excluidas.map(c=>`${c.ubicacion}: ${c.motivo}`)].join('\n');
}
