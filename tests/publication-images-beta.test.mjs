import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {imageAttachment,publicationAttachmentPath,checkedImageBlob,createImageQueue} from '../frontend/src/packages/pk06-servicios-institucionales/publication-images.ts';
const png=new Uint8Array([137,80,78,71,13,10,26,10,0,0,0,0]);
const a={id:'9007199254740993',nombre:'poster.png',tamano:'12',mime:'image/png'};
test('portadas: metadatos de imagen estrictos, no PDF, SVG ni destinos arbitrarios',()=>{assert.ok(imageAttachment(a));for(const x of [null,{...a,mime:'image/svg+xml'},{...a,mime:'application/pdf'},{...a,id:'1/2'},{...a,tamano:'50000001'},{...a,tamano:'11'},{...a,id:'9223372036854775808'}])assert.equal(imageAttachment(x),false);assert.equal(publicationAttachmentPath('1',a.id),'/api/publicaciones/1/adjuntos/'+a.id);assert.equal(publicationAttachmentPath('1',a.id,true),'/api/servicios/publicaciones/1/adjuntos/'+a.id);assert.throws(()=>publicationAttachmentPath('https://x',a.id));});
test('portadas: bytes, tamaño y firma coinciden; sólo se crea Blob raster',async()=>{assert.equal((await checkedImageBlob(new Blob([png]),a)).type,'image/png');const jpg=new Uint8Array([255,216,255,0,0,0,0,0,0,0,0,0]);assert.equal((await checkedImageBlob(new Blob([jpg]),{...a,mime:'image/jpeg'})).type,'image/jpeg');await assert.rejects(checkedImageBlob(new Blob([png]),{...a,mime:'image/jpeg'}));await assert.rejects(checkedImageBlob(new Blob([png]),{...a,tamano:'13'}));await assert.rejects(checkedImageBlob(new Blob(['<svg>1234567']),{...a,mime:'image/svg+xml'}));});
test('portadas: cola serial, cancela pendientes y recupera después de fallo',async()=>{const queue=createImageQueue(),a=new AbortController(),b=new AbortController(),order=[];let release;const first=queue(a.signal,async()=>{order.push(1);await new Promise(r=>release=r);throw Error('fallo')});const second=queue(b.signal,async()=>order.push(2));const third=queue(a.signal,async()=>order.push(3));b.abort();await Promise.resolve();assert.deepEqual(order,[1]);release();await assert.rejects(first);await assert.rejects(second,{name:'AbortError'});await third;assert.deepEqual(order,[1,3]);});
test('portadas: listado y detalle limitados a vistas públicas vigentes y orden del adjunto (estático)',()=>{const s=readFileSync('backend/src/packages/pk06-servicios-institucionales/data/publicaciones.repository.ts','utf8');assert.match(s,/vw_adjuntos_publicos_beta a WHERE a.id_version_publicacion=v.id_version_publicacion AND a.tipo_contenido IN \('image\/png','image\/jpeg'\) ORDER BY a.orden_archivo,a.id_archivo LIMIT 1\) portada FROM transversal.vw_publicacion_vigente/);assert.match(s,/jsonb_agg\(jsonb_build_object[\s\S]*'mime',a.tipo_contenido/);assert.doesNotMatch(s,/administrativo\.archivo_documental/);});
test('portadas: originales no recortados, descarga autenticada y cancelación (estático)',()=>{const s=readFileSync('frontend/src/packages/pk06-servicios-institucionales/PublicationImage.tsx','utf8');assert.match(s,/Authorization:'Bearer '\+token/);assert.match(s,/cache:'no-store'/);assert.match(s,/c.abort\(\);if\(objectUrl\)URL.revokeObjectURL/);assert.match(s,/IntersectionObserver/);const css=readFileSync('frontend/src/design-system.css','utf8');assert.match(css,/\.publication-cover img[^}]*object-fit:contain/);});
test('publicaciones: todos los tipos textuales guardan borrador antes de adjuntar y revisan portada (estático)',()=>{const s=readFileSync('frontend/src/packages/pk06-servicios-institucionales/InstitutionalPanels.tsx','utf8');assert.match(s,/types=\['COMUNICADO','CRONOGRAMA','EVENTO','TALLER'\]/);assert.match(s,/setAttachmentTarget\(old=>\(\{id:saved.id/);assert.match(s,/r\.estado==='BORRADOR'/);assert.match(s,/Portada automática/);assert.match(s,/token=\{props.token\}/);});
test('portal: contacto enlazado al final y fuente oficial explícita (estático)',()=>{const s=readFileSync('frontend/src/app/App.tsx','utf8');assert.match(s,/href="#contacto"/);assert.match(s,/<InstitutionalInformation idioma=\{idioma\}\/><\/main>/);const i=readFileSync('frontend/src/packages/pk06-servicios-institucionales/InstitutionalInformation.tsx','utf8');assert.match(i,/https:\/\/www\.uagrm\.edu\.bo\/index\.php\/carreras\/ficct-cii/);assert.match(i,/mailto:c_informatica@uagrm.edu.bo/);assert.match(i,/tel:\+59133553636/);});

test('adjuntos: selección, transferencia o estado incierto impiden autorizar',async()=>{
 const {attachmentActionBlocked}=await import('../frontend/src/packages/pk06-servicios-institucionales/publication-images.ts');
 for(const working of [false,true])for(const selected of [false,true])for(const uncertain of [false,true])assert.equal(attachmentActionBlocked(working,selected,uncertain),working||selected||uncertain);
});
test('adjuntos: sólo se confirma el original devuelto y vinculado a la revisión actual',async()=>{
 const {confirmedUpload}=await import('../frontend/src/packages/pk06-servicios-institucionales/publication-images.ts');
 const png={...a,nombre:'11.PNG'},response={id:'7',archivo:png.id},current={id:'7',revision:2,estado:'BORRADOR',adjuntos:[png]},selected={name:'11.PNG',size:12};
 assert.deepEqual(confirmedUpload('7',1,response,current,selected),png);
 for(const invalid of [undefined,{...current,revision:1},{...current,id:'8'},{...current,estado:'PUBLICADA'},{...current,adjuntos:[]},{...current,adjuntos:[{...png,tamano:'13'}]},{...current,adjuntos:[{...png,nombre:'otro.PNG'}]},{...current,adjuntos:[{...png,mime:'image/svg+xml'}]}])assert.equal(confirmedUpload('7',1,response,invalid,selected),undefined);
 assert.equal(confirmedUpload('7',1,{...response,archivo:'2'},current,selected),undefined);
 const pdf={...a,nombre:'prueba.pdf',mime:'application/pdf'};assert.deepEqual(confirmedUpload('7',1,response,{...current,adjuntos:[pdf]},{name:pdf.nombre,size:12}),pdf);
});
test('adjuntos: revisión persistida antes de liberar publicación y vista previa automática (estático)',()=>{
 const s=readFileSync('frontend/src/packages/pk06-servicios-institucionales/InstitutionalPanels.tsx','utf8');
 assert.match(s,/const blocked=attachmentActionBlocked\(working,!!file,uncertain\)/);
 assert.match(s,/const attached=confirmedUpload\(r.id,r.revision,saved,current,selected\);[\s\S]*if\(!attached\)throw[\s\S]*clearSelection\(\);setUncertain\(false\);if\(imageAttachment\(attached\)\)setPreview\(attached.id\)/);
 assert.match(s,/disabled=\{blocked\} onClick=\{\(\)=>void publicationAction\('publicar'\)\}/);
 assert.match(s,/if\(blocked\)return;await props.onAction\(a\)/);
 assert.match(s,/Se publicará solo texto, sin imagen ni documento/);
 assert.match(s,/No se confirmó la carga\. Actualizá los adjuntos/);
});
