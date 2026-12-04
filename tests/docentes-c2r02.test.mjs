import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createRequire} from 'node:module';
import {fileURLToPath} from 'node:url';
import {facultyIssues,facultyEvidence,validText} from '../frontend/src/packages/pk03-administrativa-docente/faculty-form-review.ts';
const require=createRequire(import.meta.url);
require('ts-node').register({project:fileURLToPath(new URL('../backend/tsconfig.json',import.meta.url)),transpileOnly:true});
const {datosDocentes}=require('../backend/src/packages/pk03-administrativa-docente/business/docentes.model.ts');
const hoy='2026-12-04',term='9007199254740993',periods=[term],catalog=['INTERINATO','SUPLENCIA'];
const d={naturaleza:'SOLICITUD_INDIVIDUAL',tipo:'SUPLENCIA',nombre:'Ana María Pérez',cobertura:null,fecha:'2026-12-01',modalidad:'PRESENCIAL',periodo:term,profesional:'11'};
const issues=(value,nueva=false,reg='',ci='')=>facultyIssues(value,nueva,reg,ci,hoy,periods);
const src=path=>readFileSync(new URL('../'+path,import.meta.url),'utf8');
test('C2R02: solicitud individual y datos de identidad nuevos conservan paridad del servidor',()=>{
 assert.deepEqual(issues(d),[]);assert.ok(datosDocentes(d,hoy,catalog));
 const nueva={...d,profesional:null};assert.deepEqual(issues(nueva,true,'001','002'),[]);assert.ok(datosDocentes(nueva,hoy,catalog,true));
 for(const [value,issue] of [[{...d,periodo:null},'period'],[{...d,nombre:'12345'},'name'],[{...d,profesional:null},'identity'],[{...d,modalidad:'AMBAS'},'mode'],[{...d,fecha:'2026-02-30'},'date'],[{...d,fecha:'2026-12-05'},'date'],[{...d,profesional:'9223372036854775808'},'identity']]){assert.ok(issues(value).includes(issue));assert.equal(datosDocentes(value,hoy,catalog),null);}
 assert.ok(issues({...d,periodo:'22'}).includes('period'));assert.ok(issues(nueva,true,'a\u0000','').includes('identifiers'));
});
test('C2R02: cobertura sin solicitante es independiente y no exige periodo o CV',()=>{
 const c={...d,naturaleza:'COBERTURA',tipo:'INTERINATO',nombre:null,profesional:null,cobertura:'Referencia ficticia',periodo:null,modalidad:'AMBAS'};assert.deepEqual(issues(c),[]);assert.ok(datosDocentes(c,hoy,catalog));
 for(const [v,issue] of [[{...c,cobertura:null},'coverage'],[{...c,tipo:'ANIO_SABATICO'},'type'],[{...c,profesional:'1'},'identity']]){assert.ok(issues(v).includes(issue));assert.equal(datosDocentes(v,hoy,catalog),null);}
});
test('C2R02: carta o respaldo físico/digital mantiene límite y no convierte CV en obligación',()=>{
 const max=50_000_000;assert.equal(facultyEvidence('physical','Carta','Exp. 1',undefined,max),true);assert.equal(facultyEvidence('physical','Carta','',undefined,max),false);assert.equal(facultyEvidence('none','','',undefined,max),false);
 for(const f of [{name:'x.exe',size:1},{name:'x.pdf',size:0},{name:'x.pdf',size:max+1}])assert.equal(facultyEvidence('digital','','',f,max),false);
 assert.equal(facultyEvidence('digital','','',{name:'x.PDF',size:max},max),true);assert.equal(validText('a\u0000',500),false);
});
test('C2R02: alta conserva contrato CU11, revisión de datos, permisos y acceso curricular diferido',()=>{
 const ui=src('frontend/src/packages/pk03-administrativa-docente/FacultyRequests.tsx');assert.match(ui,/!form&&!selected&&<>/);assert.match(ui,/facultyIssues\(d,newIdentity,registration,ci,today\(\),periods.map/);assert.match(ui,/!form\|\|!review\|\|confirmationIssues.length/);assert.match(ui,/if\(e===409&&form\)setReview\(null\)/);assert.match(ui,/setForm\(old=>old\?\{\.\.\.old,\.\.\.v\}:old\);setReview\(null\)/);assert.match(ui,/lazy\(\(\)=>import\('\.\/ProfessionalProfiles'\)/);assert.match(ui,/profileContext&&profiles/);assert.match(ui,/\['CARTA','RESPALDO'\]/);assert.match(ui,/req\('docentes\/alta-digital'/);assert.match(ui,/onUseIdentity:form\?returnIdentity:undefined/);assert.match(ui,/profileContext\?\.identity&&profileContext.identity.id!==i.id/);assert.match(ui,/setIdentity\(i\);setProfileContext\(null\)/);assert.match(ui,/roles.includes\('DIRECTOR'\)&&has\('CU12_RESOLVER_DOCENTES_BETA','CU11_DOCUMENTOS_DOCENTES_BETA'\)/);
 const profiles=src('frontend/src/packages/pk03-administrativa-docente/ProfessionalProfiles.tsx');assert.match(profiles,/reuse===context.identity.id/);assert.match(profiles,/contextTargetOk&&!form/);assert.match(profiles,/CU13_DOCUMENTOS_PERFILES_BETA/);assert.match(profiles,/request\('\/alta-digital'/);assert.match(profiles,/funcion:support==='digital'\?functionCode:null/);
});
test('C2R02: Ver ficha enfoca el encabezado tras renderizar la identidad exacta, incluidas nuevas aperturas',()=>{
 const ui=src('frontend/src/packages/pk04-actividades-antecedentes/InstitutionalEvents.tsx');assert.match(ui,/setSelected\(d\);setDetailEpoch\(n=>n\+1\)/);assert.match(ui,/useRevealTarget<HTMLHeadingElement>\(selected&&mode===null\?String\(detailEpoch\):null\)/);assert.match(ui,/<h3 ref=\{detailHeading\} tabIndex=\{-1\}>\{eventDetail\?\.nombre\?\?requestDetail\?\.objeto\}/);
 const shared=src('frontend/src/shared/reveal-target.ts');assert.match(shared,/node.focus\(\{preventScroll:true\}\)/);assert.match(shared,/prefers-reduced-motion: reduce/);assert.match(shared,/scrollIntoView/);
});
