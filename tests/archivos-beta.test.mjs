import test from 'node:test';
import assert from 'node:assert/strict';
import { mkdtemp,rm,writeFile,readFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { detectarArchivo,MAX_ARCHIVO,leerNombre,descargaNombre,leerDatosAlta,REFERENCIA_BETA } from '../backend/src/packages/pk02-documental-solicitudes/business/archivos.model.ts';
import { PrivateFiles } from '../backend/src/infrastructure/storage/private-files.ts';
const pdf=Buffer.from('%PDF-1.7\nTest\n%%EOF\n');
test('archivos: firma, extensión y tamaño máximo; no confiar en tipo declarado',()=>{assert.equal(detectarArchivo('carta.pdf',pdf)?.mime,'application/pdf');assert.equal(detectarArchivo('carta.jpg',pdf),null);assert.equal(detectarArchivo('carta.pdf',Buffer.from('arbitrary text data')),null);assert.equal(detectarArchivo('carta.pdf',Buffer.alloc(MAX_ARCHIVO+1)),null);});
test('archivos: nombres sin rutas, controles ni cabeceras inyectadas',()=>{assert.equal(leerNombre(encodeURIComponent('Carta García.pdf')),'Carta García.pdf');for(const n of ['../carta.pdf','a\\b.pdf','a\r\n.pdf','a\u202e.pdf','%zz'])assert.equal(leerNombre(n),null);assert.match(descargaNombre('Carta García.pdf'),/Garc%C3%ADa/);});
test('archivos: metadatos de alta acotados y referencias opacas',()=>{assert.deepEqual(leerDatosAlta(encodeURIComponent(JSON.stringify({registro:'001'}))),{registro:'001'});assert.equal(leerDatosAlta('%zz'),null);assert.equal(leerDatosAlta('x'.repeat(6001)),null);assert.equal(REFERENCIA_BETA.test('../carta.pdf'),false);});
test('archivos: almacenamiento inmutable y verificación de bytes y hash',async()=>{const root=await mkdtemp(join(tmpdir(),'di-files-'));try{const storage=new PrivateFiles(root);const a=await storage.save(pdf),b=await storage.save(pdf);assert.notEqual(a.referencia,b.referencia);assert.ok(REFERENCIA_BETA.test(a.referencia));assert.deepEqual(await storage.read(a),pdf);assert.deepEqual(await storage.read(b),pdf);const loc=join(root,a.referencia.split(':')[1]);assert.deepEqual(await readFile(loc),pdf);await writeFile(loc,Buffer.alloc(pdf.length,0));await assert.rejects(storage.read(a));await assert.rejects(storage.read({...b,referencia:'../private'}));assert.deepEqual(await storage.read(b),pdf);}finally{await rm(root,{recursive:true,force:true})}});
test('archivos: ausencia y tamaño inconsistente no producen descargas',async()=>{const root=await mkdtemp(join(tmpdir(),'di-files-'));try{const s=new PrivateFiles(root);const a=await s.save(pdf);await assert.rejects(s.read({...a,tamano:a.tamano+1}));await rm(join(root,a.referencia.split(':')[1]));await assert.rejects(s.read(a));}finally{await rm(root,{recursive:true,force:true})}});

test('archivos: límite exacto de 50 MB, aceptación de frontera y rechazo de exceso',()=>{
 assert.equal(MAX_ARCHIVO,50_000_000);
 const bytes=Buffer.alloc(MAX_ARCHIVO+1,32);pdf.copy(bytes,0);Buffer.from('%%EOF\n').copy(bytes,MAX_ARCHIVO-6);
 assert.ok(detectarArchivo('limite.pdf',bytes.subarray(0,MAX_ARCHIVO)));
 assert.ok(detectarArchivo('limite.pdf',bytes.subarray(0,MAX_ARCHIVO-1)));
 assert.equal(detectarArchivo('limite.pdf',bytes),null);
});
test('archivos: almacenamiento acepta 50 MB y rechaza un byte adicional',async()=>{
 const root=await mkdtemp(join(tmpdir(),'di-files-limit-'));try{const storage=new PrivateFiles(root);const bytes=Buffer.alloc(MAX_ARCHIVO,1);const saved=await storage.save(bytes);assert.equal(saved.tamano,MAX_ARCHIVO);assert.deepEqual(await storage.read(saved),bytes);await assert.rejects(storage.save(Buffer.alloc(MAX_ARCHIVO+1)));await assert.rejects(storage.read({...saved,tamano:MAX_ARCHIVO+1}));}finally{await rm(root,{recursive:true,force:true})}
});
test('archivos: paridad del límite cliente, parser HTTP y almacenamiento',async()=>{
 const source=await readFile(new URL('../frontend/src/packages/pk02-documental-solicitudes/PrivateAttachments.tsx',import.meta.url),'utf8');
 const parser=await readFile(new URL('../backend/src/main.ts',import.meta.url),'utf8');
 assert.match(source,/archivoMax=50_000_000;/);assert.match(parser,/useBodyParser\('raw',\{type:'application\/octet-stream',limit:MAX_ARCHIVO,inflate:false\}/);
});
