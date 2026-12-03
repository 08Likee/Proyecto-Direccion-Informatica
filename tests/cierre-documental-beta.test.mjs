import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {separarRevision,revisionCoincidencias,revisionVigente,decision} from '../backend/src/packages/pk02-documental-solicitudes/business/solicitudes.model.ts';
const a={id:'9007199254740993',fecha:'2026-12-01',modalidad:'PRESENCIAL',estado:'PENDIENTE'};
const b={...a,id:'9007199254740994',estado:'ACEPTADO'};
const review={coincidencias:[a,b],motivo:'Antecedentes distintos con documentación revisada'};
const data={tipo:'EXENCION',registro:'0001',nombre:'Estudiante Prueba',fecha:'2026-12-01',modalidad:'PRESENCIAL',periodo:'3'};
const v={anterior:data,resultado:'ACEPTADO',fundamento:'Revisión manual de antecedentes',respaldo:'8',revisado:true,confirmado:true};
test('coincidencias: revisión explícita, motivo, BIGINT exacto y límite de alcance',()=>{
 assert.deepEqual(revisionCoincidencias(review),review);
 for(const x of [{...review,motivo:''},{...review,coincidencias:[]},{...review,coincidencias:[a,a]},{...review,coincidencias:[{...a,id:12}]},{...review,coincidencias:[{...a,estado:'PUBLICADO'}]},{...review,coincidencias:[{...a,nombre:'dato adicional'}]},{...review,coincidencias:Array.from({length:21},(_,i)=>({...a,id:String(i+1)}))}])assert.equal(revisionCoincidencias(x),null);
 assert.deepEqual(separarRevision(data),{base:data,revision:null});assert.deepEqual(separarRevision({...data,revision:review}),{base:data,revision:review});assert.equal(separarRevision({...data,revision:null}),null);
});
test('coincidencias: instantánea exacta sin depender del orden, rechaza altas o cambios concurrentes',()=>{
 assert.equal(revisionVigente([],null),true);assert.equal(revisionVigente([a],null),false);assert.equal(revisionVigente([b,a],review),true);assert.equal(revisionVigente([a],review),false);assert.equal(revisionVigente([] ,review),false);
 for(const row of [{...a,estado:'RECHAZADO'},{...a,fecha:'2026-12-02'},{...a,modalidad:'VIRTUAL'},{...a,id:'8'}])assert.equal(revisionVigente([row,b],review),false);
});
test('trámites: aceptar exige referencia normativa revisada manualmente, no se inventa catálogo',()=>{
 assert.equal(decision('tramite',v),null);assert.equal(decision('tramite',{...v,referenciaRequisitos:' '}),null);assert.equal(decision('tramite',{...v,referenciaRequisitos:'Documento\ninyectado'}),null);
 assert.equal(decision('tramite',{...v,referenciaRequisitos:'Disposición oficial / versión revisada'}).referenciaRequisitos,'Disposición oficial / versión revisada');assert.ok(decision('tramite',{...v,resultado:'RECHAZADO'}));
 const special={...v,anterior:{...data,tipo:'CASO_ESPECIAL'}};assert.ok(decision('especial',special));assert.equal(decision('especial',{...special,referenciaRequisitos:'No aplica'}),null);
});
test('alta digital de correspondencia: validación, permisos, vínculo y auditoría en la misma transacción (estático)',()=>{
 const service=readFileSync(new URL('../backend/src/packages/pk02-documental-solicitudes/business/correspondencia.service.ts',import.meta.url),'utf8');const code=service.slice(service.indexOf(' createDigital('),service.indexOf(' correct('));assert.match(code,/withPermission\(auth,\[READ,WRITE,ARCHIVO_CORRESPONDENCIA\]/);assert.ok(code.indexOf('detectarArchivo')<code.indexOf('this.repo.insert'));assert.ok(code.indexOf('sameIds')<code.indexOf('this.repo.insert'));assert.ok(code.indexOf('this.repo.insert')<code.indexOf('this.files.insert'));assert.ok(code.indexOf('this.files.insert')<code.indexOf('this.files.audit'));assert.match(code,/this.files.insert\(c,'correspondencia',id,doc,true\)/);
});
test('solicitudes: altas físicas y digitales, corrección y decisión conservan trazabilidad (estático)',()=>{
 const service=readFileSync(new URL('../backend/src/packages/pk02-documental-solicitudes/business/solicitudes.service.ts',import.meta.url),'utf8');assert.equal((service.match(/revisionCoincidencias:review.revision/g)||[]).length,3);assert.match(service,/this.repo.coincidencias\(c,d,id\)/);assert.match(service,/revisionVigente\(coincidencias,revision\)/);assert.match(service,/Referencia normativa revisada manualmente/);assert.match(service,/referenciaRequisitos:v.referenciaRequisitos/);
});
