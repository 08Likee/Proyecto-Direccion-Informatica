import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {packages,live,canOpen,caseAvailability,packageNavigation,searchFunctions,recentScreens} from '../frontend/src/app/workspace/navigation.ts';
import {roleLabel,roleLabels} from '../frontend/src/app/workspace/role-labels.ts';
import {initialStaffRoles,ASSISTANT_DEFAULT_ROLE,parseStaffChange} from '../backend/src/packages/pk01-usuarios-seguridad/business/staff.model.ts';
const read=p=>readFileSync(new URL('../'+p,import.meta.url),'utf8');
const ordinary={roles:['PERSONAL_APOYO'],permisos:[]};
const base={codigo:'PERSONAL_APOYO',nombre:'Personal de apoyo',protegido:false,estado:'ACTIVO'};
const grant={codigo:ASSISTANT_DEFAULT_ROLE,nombre:'Acceso al asistente inteligente',protegido:false,estado:'ACTIVO',asistente:true,soloAsistente:true};
test('C2R062: siete mapas sin ampliar accesos operativos, búsquedas ni recientes',()=>{
 assert.equal(packageNavigation(ordinary).length,7);for(const p of packages)assert.equal(canOpen(p.id,ordinary),true);
 for(const x of live.filter(x=>x.cu!=='03'))assert.equal(canOpen(x.id,ordinary),false);
 assert.equal(packageNavigation(ordinary).find(x=>x.id==='PK07').restricted[0].id,'assistantChat');assert.equal(packageNavigation(ordinary).find(x=>x.id==='PK05').pending.length,6);
 assert.deepEqual(searchFunctions('asistente','es',ordinary),[]);assert.deepEqual(recentScreens(['assistantChat','accounts'],ordinary),[]);
 const enabled={...ordinary,permisos:['CU31_USAR_ASISTENTE_BETA']};assert.equal(canOpen('assistantChat',enabled),true);assert.equal(canOpen('facultyRequests',enabled),false);assert.equal(canOpen('institutionalSearch',enabled),false);
});
test('C2R062: catálogo distingue futuro, restricción y decisión separada del acceso de lectura',()=>{
 assert.equal(caseAvailability('18',ordinary),'planned');assert.equal(caseAvailability('29',ordinary),'available');assert.equal(caseAvailability('31',ordinary),'restricted');
 const readOnly={roles:['DIRECTOR'],permisos:['CU11_CONSULTAR_DOCENTES_BETA']};assert.equal(caseAvailability('11',readOnly),'available');assert.equal(caseAvailability('12',readOnly),'restricted');
 assert.equal(caseAvailability('12',{...readOnly,permisos:[...readOnly.permisos,'CU12_RESOLVER_DOCENTES_BETA']}),'available');assert.equal(caseAvailability('12',{...readOnly,roles:['PERSONAL_APOYO'],permisos:[...readOnly.permisos,'CU12_RESOLVER_DOCENTES_BETA']}),'restricted');
});
test('C2R062: nombres reales por código, sin exponer CFG ni modificar derechos',()=>{
 assert.equal(roleLabels(['DIRECTOR','CFG_AB'], 'es',{CFG_AB:'Consulta documental'}),'Director de Carrera · Consulta documental');
 assert.equal(roleLabel('CFG_AB','en'),'Custom role');assert.equal(roleLabel('CFG_AB','es',{CFG_AB:'CFG_AB'}),'Rol personalizado');assert.equal(roleLabel(ASSISTANT_DEFAULT_ROLE,'en'),'Intelligent assistant access');
});
test('C2R062: alta concede exclusivamente rol auxiliar válido y no lo usa como rol inicial único',()=>{
 assert.deepEqual(initialStaffRoles(base.codigo,[base,grant]),[base.codigo,grant.codigo]);assert.equal(initialStaffRoles(grant.codigo,[base,grant]),undefined);assert.equal(initialStaffRoles('DIRECTOR',[base,grant]),undefined);
 for(const unsafe of [{...grant,soloAsistente:false},{...grant,estado:'INACTIVO'},{...grant,protegido:true}])assert.deepEqual(initialStaffRoles(base.codigo,[base,unsafe]),[base.codigo]);
 assert.deepEqual(initialStaffRoles(base.codigo,[base]),[base.codigo]);
 const anterior={identificador:'R062',estado:'ACTIVA',roles:[base.codigo,grant.codigo]};assert.deepEqual(parseStaffChange({anterior,accion:'ROLES',roles:[base.codigo],confirmar:true}).roles,[base.codigo]);
});
test('C2R062: migración de catálogo sin DDL ni DML de credenciales, histórica, una vez y puerto aislado',()=>{
 const m=read('database/migrations/039_acceso_asistente_beta.sql');assert.match(m,/inet_server_port\(\) IS DISTINCT FROM 5433/);assert.match(m,/pg_advisory_xact_lock\(20261126,101\)/);assert.match(m,/Rol existente: revisar; no repetir migración/);assert.match(m,/CONFIGURABLE',false,'ACTIVO'/);assert.match(m,/p\.codigo_permiso='CU31_USAR_ASISTENTE_BETA'/);assert.match(m,/NOT rr\.es_protegido/);assert.doesNotMatch(m,/\b(?:ALTER TABLE|CREATE TABLE|UPDATE seguridad\.|DELETE FROM|GRANT )/i);assert.match(m,/COMMIT;/);
});
test('C2R062: asignación inicial solo al alta con auditoría, el menú restringido no navega ni consulta API',()=>{
 const s=read('backend/src/packages/pk01-usuarios-seguridad/business/access.service.ts'),r=read('backend/src/packages/pk01-usuarios-seguridad/data/access.repository.ts'),w=read('frontend/src/app/workspace/Workspace.tsx');assert.equal((s.match(/initialStaffRoles\(data.rol/g)||[]).length,1);assert.match(s,/createStaff\(c,data,roles\)/);assert.match(s,/\{\.\.\.data,roles,estado:'PENDIENTE_ACTIVACION'\}/);assert.match(r,/this\.staffAssignments\(c,id,roles\)/);assert.match(r,/jsonb_object_agg\(q.codigo_rol,q.nombre\)/);assert.match(w,/setRestricted\(old=>old===x.id\?null:x.id\)/);assert.doesNotMatch(w,/fetch\(/);assert.match(w,/if\(!busy&&canOpen\(s,perfil\)\)/);
});
