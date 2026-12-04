import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {live,visibleScreens,searchFunctions,packageNavigation,recentKey,recentScreens,recordRecent} from '../frontend/src/app/workspace/navigation.ts';
const read=p=>readFileSync(new URL('../'+p,import.meta.url),'utf8');
const permissions=['CU01_CONSULTAR_CUENTAS_BETA','CU02_ADMINISTRAR_ROLES_BETA','CU05_CONSULTAR_CORRESPONDENCIA_BETA','SOL_CASOS_CONSULTAR_BETA','SOL_TRAMITES_CONSULTAR_BETA','CU14_CONSULTAR_EVENTOS_BETA','CU15_CONSULTAR_AMBIENTES_BETA','CU16_CONSULTAR_TITULACION_BETA','CU17_CONSULTAR_INVESTIGACION_BETA','CU10_CONSULTAR_POA_BETA','CU11_CONSULTAR_DOCENTES_BETA','CU13_CONSULTAR_PERFILES_BETA','CU31_USAR_ASISTENTE_BETA','CU30_IMPORTAR_INFORMACION_BETA','CU17_GESTIONAR_INVESTIGACION_BETA','CU17_DOCUMENTOS_INVESTIGACION_BETA','CU24_BUSCAR_INFORMACION_BETA','AVISOS_PROPIOS_BETA','PUBLICACIONES_CONSULTAR_BETA','CU04_CONSULTAR_AUDITORIA_M01_BETA'];
const director={roles:['DIRECTOR'],permisos:permissions},none={roles:[],permisos:[]},support={roles:['PERSONAL_APOYO'],permisos:['CU05_CONSULTAR_CORRESPONDENCIA_BETA','CU16_CONSULTAR_TITULACION_BETA']};
test('C2R04: búsqueda por prefijo real antes de coincidencias internas, sin tilde, alias y ambos idiomas',()=>{
 assert.equal(searchFunctions('corres','es',director)[0].id,'correspondence');
 assert.equal(searchFunctions('  TITULACION  ','es',director)[0].id,'graduationRecords');
 assert.equal(searchFunctions('perfiles profesionales','es',director)[0].id,'professionalProfiles');
 assert.equal(searchFunctions('graduation','en',director)[0].id,'graduationRecords');
 assert.ok(searchFunctions('c','es',director)[0].es.startsWith('C'));
 assert.deepEqual(searchFunctions('','es',director),[]);assert.deepEqual(searchFunctions('xyz123','es',director),[]);
});
test('C2R04: búsqueda solo operativa y autorizada, ni cargo ni alias habilitan funciones',()=>{
 assert.deepEqual(searchFunctions('corres','es',none),[]);assert.deepEqual(searchFunctions('roles','es',support),[]);
 assert.deepEqual(searchFunctions('corres','es',support).map(x=>x.id),['correspondence']);
 assert.deepEqual(searchFunctions('planificación académica','es',director),[]);
 assert.ok(searchFunctions('a','es',director).length<=10);
});
test('C2R04: mapa de paquetes para todo personal; funciones operativas solo con permisos efectivos',()=>{
 assert.equal(packageNavigation(director).length,7);assert.equal(packageNavigation(director).find(p=>p.id==='PK05').functions.length,0);
 assert.equal(packageNavigation(support).length,7);assert.ok(packageNavigation(support).every(p=>p.mapAllowed));
 assert.equal(packageNavigation(support).find(p=>p.id==='PK02').functions[0].id,'correspondence');
 assert.deepEqual(packageNavigation(director).flatMap(p=>p.functions.map(f=>f.id)).sort(),visibleScreens(director).map(f=>f.id).sort());
});
test('C2R04: diez recientes distintos, por último acceso; excluye Inicio, Mi cuenta y mapas',()=>{
 const ids=live.filter(x=>x.cu!=='03').map(x=>x.id);let h=[];
 for(const id of ids)h=recordRecent(h,id,director);
 assert.deepEqual(h,ids.slice(-10).reverse());h=recordRecent(h,h[5],director);assert.equal(h[0],ids.slice(-10).reverse()[5]);assert.equal(new Set(h).size,10);
 for(const id of ['home','profile','preferences','security','PK01'])assert.deepEqual(recordRecent(h,id,director),h);
});
test('C2R04: recientes filtran valores manipulados y permisos revocados, clave textual por cuenta',()=>{
 assert.deepEqual(recentScreens(['roles','correspondence','correspondence',null,{},'graduationRecords','home'],support),['correspondence','graduationRecords']);
 assert.deepEqual(recentScreens('correspondence',support),[]);assert.deepEqual(recentScreens(['correspondence'],none),[]);
 assert.notEqual(recentKey('9007199254740992'),recentKey('9007199254740993'));assert.equal(recentKey('../1'),null);
});
test('C2R04: búsqueda local, sesión por cuenta, cierre original, no traducción externa y etiqueta accesible',()=>{
 const w=read('frontend/src/app/workspace/Workspace.tsx'),s=read('frontend/src/app/workspace/FunctionSearch.tsx'),a=read('frontend/src/packages/pk01-usuarios-seguridad/Access.tsx'),html=read('frontend/index.html'),r=read('frontend/src/packages/pk04-actividades-antecedentes/AcademicRecords.tsx');
 assert.match(w,/recordRecent\(old,screen,perfil\)/);assert.match(w,/recentScreens\(recent,perfil\)/);assert.match(w,/onClick=\{logout\}/);assert.match(a,/<Workspace key=\{perfil.id\}/);assert.match(a,/request\('salir','POST'\)/);assert.doesNotMatch(s,/fetch\(|localStorage|\/api\//);assert.match(s,/aria-activedescendant/);assert.match(html,/translate="no"/);assert.match(html,/name="google" content="notranslate"/);assert.match(r,/Nombre completo del estudiante/);assert.match(r,/graduation-student-name-help/);
});
