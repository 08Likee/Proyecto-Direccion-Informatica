import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {canonicalCivil,validInterval,reviewMatches,validText,validEvidence} from '../frontend/src/packages/pk04-actividades-antecedentes/event-form-review.ts';
const interval={inicio:'2026-12-04T08:00',fin:'2026-12-04T10:00'};
const review={ambiente:'1',intervalo:{inicio:'2026-12-04T08:00:00.000000',fin:'2026-12-04T10:00:00.000000'},conflicto:false,sello:'a'.repeat(64)};
test('C2R01: intervalo civil exacto; fecha inválida, zona, igualdad y reversión rechazadas',()=>{
 assert.equal(canonicalCivil(interval.inicio),review.intervalo.inicio);assert.equal(validInterval(interval),true);
 for(const v of ['2026-02-29T08:00','0000-01-01T08:00','2026-12-04T24:00','2026-12-04T08:00Z','2026-12-04T08:00:00.001'])assert.equal(canonicalCivil(v),null);
 assert.equal(validInterval({...interval,fin:interval.inicio}),false);assert.equal(validInterval({inicio:interval.fin,fin:interval.inicio}),false);
});
test('C2R01: revisión pertenece al ambiente e intervalo exactos; no se acepta sello ajeno o ausente',()=>{
 assert.equal(reviewMatches(review,'1',interval),true);assert.equal(reviewMatches({...review,conflicto:true},'1',interval),true);
 assert.equal(reviewMatches(review,'2',interval),false);assert.equal(reviewMatches(review,'1',{...interval,fin:'2026-12-04T10:01'}),false);assert.equal(reviewMatches({...review,sello:'x'},'1',interval),false);assert.equal(reviewMatches(null,'1',interval),false);
});
test('C2R01: respaldo obligatorio para solicitud y opcional para evento; límites de archivo y referencias',()=>{
 assert.equal(validText('   ',250),false);assert.equal(validText('x\u0000',250),false);assert.equal(validText('Unidad ficticia',250),true);
 assert.equal(validEvidence('none','','',undefined,50_000_000,false),false);assert.equal(validEvidence('none','','',undefined,50_000_000,true),true);
 assert.equal(validEvidence('physical','Carta','Exp. 1',undefined,50_000_000,false),true);assert.equal(validEvidence('physical','Carta','',undefined,50_000_000,false),false);
 for(const f of [{name:'carta.exe',size:1},{name:'carta.pdf',size:0},{name:'carta.pdf',size:50_000_001}])assert.equal(validEvidence('digital','','',f,50_000_000,false),false);
 assert.equal(validEvidence('digital','','',{name:'carta.PDF',size:50_000_000},50_000_000,false),true);
});
test('C2R01: consulta independiente, formulario propio, revisión invalidada, permisos y contrato de alta conservados',()=>{
 const ui=readFileSync(new URL('../frontend/src/packages/pk04-actividades-antecedentes/InstitutionalEvents.tsx',import.meta.url),'utf8');
 assert.match(ui,/setDraftRoom\(room\);setDraftSpan\(\{\.\.\.span\}\);setDraftAvailability\(null\)/);
 assert.match(ui,/changeDraftSpan\(i:Interval\)\{setDraftSpan\(i\);setDraftAvailability\(null\);setConflictReview\(false\)/);
 assert.match(ui,/changeDraftRoom\(id:string\)\{setDraftRoom\(id\);setDraftAvailability\(null\);setConflictReview\(false\)/);
 assert.match(ui,/datos:\{ambiente:draftRoom,organizador:organizer,objeto:object,\.\.\.draftSpan\},sello:draftAvailability.sello,conflictoRevisado:conflictReview,confirmado:true/);
 assert.match(ui,/requestIssues.length\|\|!draftAvailability\|\|!canRooms\|\|!canWrite\|\|!canDocs/);
 assert.match(ui,/if\(e===409\)\{setDraftAvailability\(null\);setConflictReview\(false\);\}/);
 assert.match(ui,/setMode\(null\);setDraftAvailability\(null\);setConflictReview\(false\);setNotice/);
});
