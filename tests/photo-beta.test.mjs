import test from 'node:test';
import assert from 'node:assert/strict';
import {photoMime,photoMetadata,MAX_PHOTO} from '../backend/src/packages/pk01-usuarios-seguridad/business/photo.model.ts';
const png=Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+aFioAAAAASUVORK5CYII=','base64');
test('fotografía: PNG con estructura, límite y dimensiones; rechaza texto y truncados',()=>{
 assert.equal(photoMime(png),'image/png');assert.equal(photoMime(Buffer.from('<svg onload="alert(1)"></svg>')),undefined);assert.equal(photoMime(png.subarray(0,-1)),undefined);assert.equal(photoMime(Buffer.alloc(MAX_PHOTO+1)),undefined);const big=Buffer.from(png);big.writeUInt32BE(5000,16);assert.equal(photoMime(big),undefined);
});
test('fotografía: referencia opaca, hash y tamaño no permiten rutas ni formatos activos',()=>{
 const meta={referencia:'beta-privado:12345678-1234-4234-8234-123456789abc',hash:'a'.repeat(64),tamano:png.length,mime:'image/png'};assert.deepEqual(photoMetadata(JSON.stringify(meta)),meta);for(const m of [{...meta,referencia:'../archivo'},{...meta,mime:'image/svg+xml'},{...meta,tamano:MAX_PHOTO+1},{...meta,hash:'x'}])assert.equal(photoMetadata(JSON.stringify(m)),undefined);
});
