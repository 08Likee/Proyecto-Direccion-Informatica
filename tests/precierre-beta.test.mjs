import test from 'node:test';
import assert from 'node:assert/strict';
import { EventEmitter } from 'node:events';
import { readFileSync } from 'node:fs';
import { createTransferGate } from '../backend/src/infrastructure/storage/transfer-gate.ts';
import { readPublicLink, publicLink } from '../frontend/src/packages/pk06-servicios-institucionales/public-link.ts';
const token='Bearer '+'a'.repeat(43);
function invoke(gate, headers={}, method='POST') {
 const req={method,headers:{'content-type':'application/octet-stream',authorization:token,...headers}};
 const res=new EventEmitter();res.headers={};res.setHeader=(k,v)=>res.headers[k]=v;res.end=()=>res.emit('finish');let passed=false;gate(req,res,()=>{passed=true});return {res,passed};
}
test('transferencias: dos simultáneas, liberación única ante finish y close',()=>{
 const gate=createTransferGate(2,50_000_000);const a=invoke(gate),b=invoke(gate);assert.ok(a.passed&&b.passed);const c=invoke(gate);assert.equal(c.res.statusCode,429);assert.equal(c.res.headers['Retry-After'],'5');a.res.emit('finish');a.res.emit('close');const d=invoke(gate);assert.ok(d.passed);assert.equal(invoke(gate).res.statusCode,429);b.res.emit('close');assert.ok(invoke(gate).passed);
});
test('transferencias: límite exacto, cabecera, compresión y consultas normales',()=>{
 const gate=createTransferGate(2,50_000_000);assert.equal(invoke(gate,{authorization:'bad'}).res.statusCode,401);assert.equal(invoke(gate,{'content-length':'50000001'}).res.statusCode,413);assert.equal(invoke(gate,{'content-encoding':'gzip'}).res.statusCode,415);assert.ok(invoke(gate,{'content-length':'50000000'}).passed);assert.ok(invoke(gate).passed);assert.ok(invoke(gate,{},'GET').passed);assert.ok(invoke(gate,{'content-type':'application/json'}).passed);
});
test('transferencias: middleware anterior al parser y límite conservado',()=>{const s=readFileSync('backend/src/main.ts','utf8');assert.ok(s.indexOf('app.use(createTransferGate(2, MAX_ARCHIVO))')<s.indexOf("app.useBodyParser('raw'"));assert.ok(s.includes('limit:MAX_ARCHIVO'));});
test('portal: enlace directo exacto, sin redondear ni aceptar rutas arbitrarias',()=>{
 for(const id of ['1','9007199254740993','9223372036854775807'])assert.equal(readPublicLink(publicLink(id)),id);
 for(const id of ['0','01','9223372036854775808','-1','1/2','%31','1?x=2','']){assert.equal(readPublicLink('#publicaciones/'+id),'invalid');assert.throws(()=>publicLink(id));}
 for(const hash of ['','#inicio','#publicaciones','#facultad','#activacion'])assert.equal(readPublicLink(hash),null);
});
test('portal: detalle y adjuntos de una única instantánea SQL pública',()=>{const s=readFileSync('backend/src/packages/pk06-servicios-institucionales/data/publicaciones.repository.ts','utf8');assert.match(s,/jsonb_agg[\s\S]*vw_adjuntos_publicos_beta[\s\S]*vw_publicacion_vigente/);assert.match(s,/id_version_publicacion=\$1::bigint/);});
