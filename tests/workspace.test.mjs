import test from 'node:test';
import assert from 'node:assert/strict';
import {packages,canOpen,visibleScreens} from '../frontend/src/app/workspace/navigation.ts';
test('catálogo contiene los 34 casos únicos y siete paquetes',()=>{
 assert.equal(packages.length,7);const all=packages.flatMap(p=>p.cases.map(c=>Number(c[0]))).sort((a,b)=>a-b);assert.deepEqual(all,Array.from({length:34},(_,i)=>i+1));
 assert.equal(packages.flatMap(p=>p.cases).filter(c=>c[3]===1).length,12);
});
test('la consulta de cuentas exige director y permiso y el catálogo no es autorización',()=>{
 const empty={roles:[],permisos:[]};assert.deepEqual(visibleScreens(empty).map(s=>s.id),['profile','preferences','security']);assert.equal(canOpen('PK01',empty),false);
 assert.equal(canOpen('accounts',{roles:['DIRECTOR'],permisos:[]}),false);
 assert.equal(canOpen('accounts',{roles:[],permisos:['CU01_CONSULTAR_CUENTAS_BETA']}),false);
 assert.equal(canOpen('accounts',{roles:['DIRECTOR'],permisos:['CU01_CONSULTAR_CUENTAS_BETA']}),true);
 assert.equal(canOpen('PK07',{roles:['DIRECTOR'],permisos:[]}),true);
});
test('auditoría depende de su permiso específico, no del título de Director',()=>{
 assert.equal(canOpen('audit',{roles:['DIRECTOR'],permisos:[]}),false);
 assert.equal(canOpen('audit',{roles:['PERSONAL_APOYO'],permisos:['CU04_CONSULTAR_AUDITORIA_M01_BETA']}),true);
});
