import test from 'node:test';
import assert from 'node:assert/strict';
import {createRequire} from 'node:module';
import {fileURLToPath} from 'node:url';
import {fixturePdf} from '../scripts/datos-aceptacion-beta.mjs';
const require=createRequire(import.meta.url);require('ts-node').register({project:fileURLToPath(new URL('../backend/tsconfig.json',import.meta.url)),transpileOnly:true});
const {formatoImportacion,leerExtraccionOOXML,leerPdfTexto,ejecutarExtractor,extraerDocumentoLocal,MAX_IMPORTACION}=require('../backend/src/infrastructure/document-extraction/local-extractor.ts');
const {mapearInvestigacion,selloRevisionImportacion,propuestaInvestigacion}=require('../backend/src/packages/pk06-servicios-institucionales/business/importacion.model.ts');
const row={ubicacion:'Hoja Datos, fila 2',celdas:['Trabajo de prueba','Ana Ficticia','2024-02-29','', 'Fuente de prueba'].map((valor,i)=>({ubicacion:`Celda ${i+1}`,valor,tipo:'TEXTO'}))};
const map={titulo:0,autor:1,realizacion:2,publicacion:3,descripcion:4};
const d=mapearInvestigacion(row,map).interpretado;
const result={estado:'EXTRAIDO',formato:'XLSX',unidades:[row],advertencias:[]};
test('C2A07 base: firma y extensión real preliminar, límite y nombre sin rutas',()=>{const pdf=fixturePdf('Ficticio',['Prueba']);assert.equal(formatoImportacion('a.pdf',pdf),'PDF');assert.equal(formatoImportacion('a.xlsx',pdf),null);assert.equal(formatoImportacion('../a.pdf',pdf),null);assert.equal(formatoImportacion('a.doc',Buffer.alloc(30)),null);assert.equal(formatoImportacion('a.pdf',Buffer.alloc(MAX_IMPORTACION+1)),null);});
test('C2A07 base: salida de extractor cerrada por esquema, origen único y tamaño',()=>{assert.deepEqual(leerExtraccionOOXML(JSON.stringify(result),'XLSX'),result);assert.equal(leerExtraccionOOXML(JSON.stringify(result),'DOCX').estado,'NO_EXTRAIDO');assert.equal(leerExtraccionOOXML(JSON.stringify({...result,unidades:[row,row]}),'XLSX').estado,'NO_EXTRAIDO');assert.equal(leerExtraccionOOXML(JSON.stringify({...result,unidades:[{...row,celdas:[{...row.celdas[0],extra:1}]}]}),'XLSX').estado,'NO_EXTRAIDO');assert.equal(leerExtraccionOOXML('x'.repeat(3_000_001),'XLSX').codigo,'LIMITE_DOCUMENTAL');});
test('C2A07 base: PDF conserva página y línea; no deduce texto de escaneo',()=>{const p=leerPdfTexto('Título\n\n  Línea\f \fTexto\f');assert.equal(p.estado,'EXTRAIDO');assert.deepEqual(p.unidades.map(x=>x.ubicacion),['Página 1, línea 1','Página 1, línea 3','Página 3, línea 1']);assert.ok(p.advertencias.includes('PAGINA_SIN_TEXTO_OCR_PENDIENTE'));assert.equal(leerPdfTexto('x\f'.repeat(51)).estado,'NO_EXTRAIDO');});
test('C2A07 base: subprocess sin shell, timeout, ausencia y salida acotada',async()=>{assert.deepEqual(await ejecutarExtractor(process.execPath,['-e','process.stdout.write("ok")'],Buffer.alloc(0)),{ok:true,output:'ok'});assert.equal((await ejecutarExtractor(process.execPath,['-e','setInterval(()=>{},1000)'],Buffer.alloc(0),50)).codigo,'TIEMPO_EXTRACCION_AGOTADO');assert.equal((await ejecutarExtractor('di-extractor-inexistente-test',[],Buffer.alloc(0))).codigo,'EXTRACTOR_NO_DISPONIBLE');assert.equal((await ejecutarExtractor(process.execPath,['-e','process.stdout.write("x".repeat(3000001))'],Buffer.alloc(0))).codigo,'LIMITE_DOCUMENTAL');});
test('C2A07 base: mapeo explícito conserva original, no inventa fecha de publicación',()=>{assert.equal(d.realizacion,'2024-02-29');assert.equal(d.publicacion,null);assert.equal(mapearInvestigacion(row,map).original,row);assert.equal(mapearInvestigacion(row,{...map,autor:0}).interpretado,null);assert.equal(mapearInvestigacion(row,{...map,titulo:10}).interpretado,null);});
test('C2A07 base: fórmula, serial de Excel y errores no pasan como datos interpretados',()=>{for(const tipo of ['FORMULA_NO_EVALUADA','NUMERO_ORIGINAL','ERROR_ORIGINAL']){const copy=structuredClone(row);copy.celdas[3]={...copy.celdas[3],tipo,valor:tipo==='FORMULA_NO_EVALUADA'?'':'45000'};assert.equal(mapearInvestigacion(copy,map).interpretado,null);}const copy=structuredClone(row);copy.celdas[2].valor='2024-02-30';assert.equal(mapearInvestigacion(copy,map).interpretado,null);});
test('C2A07 base: revisión explícita de creación, corrección o exclusión y rechazo de versión obsoleta',()=>{const actual={id:'9007199254740993',revision:2,original:row,coincidencias:[{id:'18',etiqueta:'Trabajo similar',identidad:false}]};const sello=selloRevisionImportacion(actual.id,2,row,d,actual.coincidencias);const b={operacion:'CREAR',datos:d,coincidencia:null,motivo:'Es otro trabajo',sello};assert.equal(propuestaInvestigacion(b,actual).operacion,'CREAR');assert.equal(propuestaInvestigacion({...b,motivo:null},actual),null);assert.equal(propuestaInvestigacion(b,{...actual,revision:3}),null);assert.equal(propuestaInvestigacion({...b,operacion:'CORREGIR',coincidencia:'19'},actual),null);assert.equal(propuestaInvestigacion({...b,operacion:'CORREGIR',coincidencia:'18'},actual).operacion,'CORREGIR');assert.equal(propuestaInvestigacion({...b,operacion:'EXCLUIR',datos:null,sello:selloRevisionImportacion(actual.id,2,row,null,actual.coincidencias)},actual).operacion,'EXCLUIR');});
test('C2A07 base: archivo no admitido nunca ejecuta extractor',async()=>{assert.deepEqual(await extraerDocumentoLocal('a.docm',Buffer.alloc(30)),{estado:'NO_EXTRAIDO',codigo:'FORMATO_NO_ADMITIDO'});});

test('C2A07 PDF compatible: fuente temporal exacta, salida por stdout, sin nombre del usuario ni stdin',async()=>{
 const {extraerPdfLocal}=require('../backend/src/infrastructure/document-extraction/local-extractor.ts');
 const {readFile,stat,access}=await import('node:fs/promises');const {join}=await import('node:path');
 const pdf=fixturePdf('Ficticio',['Prueba']);let path;
 const r=await extraerPdfLocal(pdf,async(cmd,args,input,timeout,cwd)=>{
  path=cwd;assert.equal(cmd,'pdftotext');assert.deepEqual(args,['-layout','-enc','UTF-8','-f','1','-l','51','source.pdf','-']);assert.equal(input.length,0);assert.equal(timeout,15000);
  assert.deepEqual(await readFile(join(cwd,'source.pdf')),pdf);
  if(process.platform!=='win32'){assert.equal((await stat(cwd)).mode&0o077,0);assert.equal((await stat(join(cwd,'source.pdf'))).mode&0o077,0);}
  return {ok:true,output:'Prueba\f'};
 });
 assert.equal(r.estado,'EXTRAIDO');assert.ok(path);await assert.rejects(access(path),{code:'ENOENT'});
});
test('C2A07 PDF compatible: elimina temporal incluso ante fallo o excepción y no simula extracción',async()=>{
 const {extraerPdfLocal}=require('../backend/src/infrastructure/document-extraction/local-extractor.ts');const {access}=await import('node:fs/promises');
 const pdf=fixturePdf('Ficticio',['Prueba']);let path;
 for(const throws of [false,true]){const r=await extraerPdfLocal(pdf,async(_cmd,_args,_input,_timeout,cwd)=>{path=cwd;if(throws)throw new Error('ficticio');return {ok:false,codigo:'TIEMPO_EXTRACCION_AGOTADO'};});assert.equal(r.estado,'NO_EXTRAIDO');assert.equal(r.codigo,throws?'EXTRACCION_FALLIDA':'TIEMPO_EXTRACCION_AGOTADO');await assert.rejects(access(path),{code:'ENOENT'});}
 let called=false;assert.equal((await extraerPdfLocal(Buffer.alloc(30),async()=>{called=true;throw new Error();})).codigo,'FORMATO_NO_ADMITIDO');assert.equal(called,false);
});
