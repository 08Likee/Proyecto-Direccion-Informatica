import test from 'node:test';
import assert from 'node:assert/strict';
import {canWriteStaff,STAFF_WRITE,ROLE_WRITE,staffId,identifier,parseStaffChange,sameStaff,assignableRoles} from '../backend/src/packages/pk01-usuarios-seguridad/business/staff.model.ts';
const anterior={identificador:'0012-SC',estado:'ACTIVA',roles:['APOYO']};
const change=(accion,data={})=>({anterior,accion,confirmar:true,...data});
test('administración de cuentas y asignaciones requieren permiso específico y Director',()=>{
 assert.equal(canWriteStaff({roles:['DIRECTOR'],permisos:[STAFF_WRITE]}),true);
 assert.equal(canWriteStaff({roles:['DIRECTOR'],permisos:[ROLE_WRITE]}),false);
 assert.equal(canWriteStaff({roles:['APOYO'],permisos:[STAFF_WRITE]}),false);
 assert.equal(canWriteStaff({roles:['DIRECTOR'],permisos:[ROLE_WRITE]},ROLE_WRITE),true);
});
test('rectificación conserva ceros, rechaza controles y campos no admitidos',()=>{
 assert.equal(staffId('9223372036854775807'),true);assert.equal(staffId('9223372036854775808'),false);assert.equal(staffId(39),false);
 assert.equal(identifier('0012-SC'),true);assert.equal(identifier('a\n'),false);
 assert.deepEqual(parseStaffChange(change('IDENTIFICADOR',{identificador:' 0009-LP '})),{anterior,accion:'IDENTIFICADOR',identificador:'0009-LP'});
 for(const bad of [{identificador:'0012-SC'},{identificador:'a',correo:'a@b.test'},{identificador:'a',confirmar:false}]) assert.equal(parseStaffChange(change('IDENTIFICADOR',bad)),undefined);
});
test('cambio de estado no activa pendientes ni acepta repetición de estado',()=>{
 assert.equal(parseStaffChange(change('ESTADO',{estado:'INACTIVA'}))?.estado,'INACTIVA');
 assert.equal(parseStaffChange(change('ESTADO',{estado:'ACTIVA'})),undefined);
 assert.equal(parseStaffChange(change('ESTADO',{estado:'ACTIVA',anterior:{...anterior,estado:'PENDIENTE_ACTIVACION'}})),undefined);
 assert.equal(parseStaffChange(change('ESTADO',{estado:'ACTIVA',anterior:{...anterior,estado:'INACTIVA'}}))?.estado,'ACTIVA');
});
test('asignaciones ordinarias no aceptan Director, duplicados, vacío o cuentas inactivas',()=>{
 assert.deepEqual(parseStaffChange(change('ROLES',{roles:['COORDINADOR']}))?.roles,['COORDINADOR']);
 for(const roles of [[],['DIRECTOR'],['APOYO','APOYO'],['x'],['APOYO']]) assert.equal(parseStaffChange(change('ROLES',{roles})),undefined);
 assert.equal(parseStaffChange(change('ROLES',{roles:['COORDINADOR'],anterior:{...anterior,estado:'INACTIVA'}})),undefined);
});
test('catálogo de asignación solo admite roles activos y no protegidos',()=>{
 const catalog=[{codigo:'APOYO',nombre:'Apoyo',protegido:false,estado:'ACTIVO'},{codigo:'DIRECTOR',nombre:'Director',protegido:true,estado:'ACTIVO'},{codigo:'CFG_X',nombre:'X',protegido:false,estado:'INACTIVO'}];
 assert.equal(assignableRoles(['APOYO'],catalog),true);for(const roles of [[],['DIRECTOR'],['CFG_X'],['OTRO']])assert.equal(assignableRoles(roles,catalog),false);
});
test('instantánea de confirmación detecta cambios sin depender del orden de roles',()=>{
 const a={...anterior,roles:['APOYO','CFG_X']};assert.equal(sameStaff(a,{...a,roles:['CFG_X','APOYO']}),true);assert.equal(sameStaff(a,{...a,estado:'INACTIVA'}),false);assert.equal(sameStaff(a,{...a,identificador:'12-SC'}),false);assert.equal(sameStaff(a,{...a,roles:['APOYO']}),false);
});
