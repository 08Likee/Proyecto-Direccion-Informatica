import test from 'node:test';
import assert from 'node:assert/strict';
import {canAdminRoles,parseRoleCreate,parseRolePermissions,roleId,samePermissions,allowedPermissions,editableRole,ROLE_ADMIN_PERMISSION} from '../backend/src/packages/pk01-usuarios-seguridad/business/roles.model.ts';
import {canOpen,packageSections,packages} from '../frontend/src/app/workspace/navigation.ts';
const fixture={nombre:'Consulta documental',descripcion:'Rol de prueba',permisos:['9007199254740993'],confirmar:true};
test('administración de roles exige titularidad y permiso específico en ambos lados',()=>{
 for(const [p,ok] of [[{roles:['DIRECTOR'],permisos:[ROLE_ADMIN_PERMISSION]},true],[{roles:['DIRECTOR'],permisos:[]},false],[{roles:['COORDINADOR'],permisos:[ROLE_ADMIN_PERMISSION]},false]]){assert.equal(canAdminRoles(p),ok);assert.equal(canOpen('roles',p),ok);}
});
test('alta valida campos, confirmación explícita y BIGINT sin redondeo',()=>{
 assert.deepEqual(parseRoleCreate(fixture),{nombre:fixture.nombre,descripcion:fixture.descripcion,permisos:fixture.permisos});
 for(const v of [{...fixture,confirmar:false},{...fixture,nombre:' '},{...fixture,nombre:'X\n'},{...fixture,permisos:['1','1']},{...fixture,permisos:[1]},{...fixture,permisos:['9223372036854775808']},{...fixture,protegido:true},{...fixture,nombre:'a'.repeat(101)}])assert.equal(parseRoleCreate(v),undefined);
 assert.equal(roleId('9223372036854775807'),true);
});
test('catálogo autoriza únicamente permisos disponibles no reservados',()=>{
 const c=[{id:'1',disponible:true,reservado:false},{id:'2',disponible:false,reservado:false},{id:'3',disponible:true,reservado:true}];
 assert.equal(allowedPermissions(['1'],c),true);for(const id of ['2','3','4'])assert.equal(allowedPermissions([id],c),false);
});
test('rol protegido, institucional e inactivo no son editables por este flujo',()=>{
 assert.ok(editableRole({tipo:'CONFIGURABLE',estado:'ACTIVO',protegido:false}));for(const r of [{tipo:'PREDEFINIDO',estado:'ACTIVO',protegido:true},{tipo:'PREDEFINIDO',estado:'ACTIVO',protegido:false},{tipo:'CONFIGURABLE',estado:'INACTIVO',protegido:false}])assert.equal(editableRole(r),false);
});
test('edición compara instantánea anterior completa y valida el cuerpo',()=>{
 assert.deepEqual(parseRolePermissions({anteriores:['2','1'],permisos:['3'],confirmar:true}),{anteriores:['1','2'],permisos:['3']});assert.equal(parseRolePermissions({anteriores:['1'],permisos:[],confirmar:false}),undefined);assert.equal(samePermissions(['1','2'],['2','1']),true);assert.equal(samePermissions(['1'],['2']),false);
});
test('agrupaciones conservan trazabilidad sin duplicar casos dependientes',()=>{
 const all=packages.flatMap(p=>packageSections(p.id).flatMap(s=>s.ids)).sort();assert.deepEqual(all,Array.from({length:34},(_,i)=>String(i+1).padStart(2,'0')));assert.deepEqual(packageSections('PK02').map(s=>s.ids),[['05'],['06','07'],['08','09']]);
});
