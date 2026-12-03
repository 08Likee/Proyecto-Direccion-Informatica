import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {pdfAttachment,checkedPdfBlob} from '../frontend/src/packages/pk06-servicios-institucionales/publication-pdfs.ts';
import {detectarArchivo} from '../backend/src/packages/pk02-documental-solicitudes/business/archivos.model.ts';
import {fixturePdf} from '../scripts/datos-aceptacion-beta.mjs';
const bytes=fixturePdf('Vista previa',['Documento ficticio de aceptación.']);
const a={id:'9007199254740993',nombre:'comunicado.PDF',tamano:String(bytes.length),mime:'application/pdf'};
test('PDF: metadatos limitados a PDF y BIGINT, sin URL arbitraria',()=>{
 assert.ok(pdfAttachment(a));
 for(const x of [null,{...a,id:'1/2'},{...a,id:'9223372036854775808'},{...a,nombre:'x.html'},{...a,mime:'text/html'},{...a,tamano:'50000001'},{...a,tamano:'0'}])assert.equal(pdfAttachment(x),false);
});
test('PDF: paridad de firma, tamaño y cierre con backend, MIME fijo',async()=>{
 assert.equal(detectarArchivo(a.nombre,bytes)?.mime,'application/pdf');
 const blob=await checkedPdfBlob(new Blob([bytes],{type:'application/octet-stream'}),a);
 assert.equal(blob.type,'application/pdf');assert.deepEqual(Buffer.from(await blob.arrayBuffer()),bytes);
 for(const raw of [Buffer.from('<html>contenido peligroso</html>'),Buffer.from('%PDF-1.7\n<html>sin cierre</html>')]){
  assert.equal(detectarArchivo(a.nombre,raw),null);await assert.rejects(checkedPdfBlob(new Blob([raw]),{...a,tamano:String(raw.length)}));
 }
 await assert.rejects(checkedPdfBlob(new Blob([bytes]),{...a,tamano:'12'}));
});
test('PDF: vista explícita única, descarga original y limpieza; sólo detalle público (estático)',()=>{
 const s=readFileSync('frontend/src/packages/pk06-servicios-institucionales/PublicationPdfs.tsx','utf8');
 const p=readFileSync('frontend/src/packages/pk06-servicios-institucionales/Publicaciones.tsx','utf8');
 const i=readFileSync('frontend/src/packages/pk06-servicios-institucionales/PublicationImage.tsx','utf8');
 assert.match(s,/selected===a.id&&<PdfPreview/);assert.match(s,/enqueuePublicationDownload\(c.signal/);assert.match(i,/enqueuePublicationDownload\(c.signal/);
 assert.match(s,/publicationAttachmentPath\(version,id\)/);assert.match(s,/redirect:'error',credentials:'omit'/);assert.match(s,/c.abort\(\);if\(objectUrl\)URL.revokeObjectURL/);
 assert.match(s,/<iframe src=\{url\} title=/);assert.match(p,/<PublicationPdfs key=\{detail.id\}/);assert.match(p,/href=\{publicationAttachmentPath\(detail.id,a.id\)\} download/);
 assert.doesNotMatch(s,/Authorization|dangerouslySetInnerHTML|\/api\/servicios/);
});
