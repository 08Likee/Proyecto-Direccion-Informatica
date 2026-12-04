import test from 'node:test';
import assert from 'node:assert/strict';
import {nuevaCredencialValida,credencialValida} from '../backend/src/packages/pk01-usuarios-seguridad/business/access.model.ts';
import {validNewPassword} from '../frontend/src/packages/pk01-usuarios-seguridad/password-policy.ts';
import {auditFilters,auditId,canReadAudit,AUDIT_PERMISSION} from '../backend/src/packages/pk01-usuarios-seguridad/business/audit.model.ts';
test('política de contraseña mínima 10 y 4 categorías; paridad cliente-servidor',()=>{
 for(const [v,ok] of [['LpM123456!',true],['A1234567b!',true],['Ábcdefghi1#',true],['Abcdef12! ',true],['Aa123456!',false],['abcdefghijkl1!',false],['ABCDEFGHIJ1!',false],['Abcdefghij!',false],['Abcdefgh123',false],['Abcdefghi1 ',false],['Abcdefghi1!\n',false],['Abcdefghi1!\u200d',false],['Aa1!'+'é'.repeat(600),false]]){assert.equal(nuevaCredencialValida(v),ok,v);assert.equal(validNewPassword(v),ok,v);}
 assert.ok(credencialValida('antigua')); // login no exige política de altas a credenciales previas
});
test('auditoría: solo permiso explícito del ámbito M01',()=>{assert.ok(canReadAudit({permisos:[AUDIT_PERMISSION]}));assert.equal(canReadAudit({permisos:['CU01_CONSULTAR_CUENTAS_BETA']}),false);});
test('auditoría: fechas reales, ámbito y paginación validados',()=>{assert.deepEqual(auditFilters({desde:'2024-02-29',hasta:'2024-03-01',actor:'9007199254740993',modulo:'M01',accion:'INICIO_SESION',recurso:'SIN_RECURSO',resultado:'FALLIDO',canal:'WEB',pagina:'2'}),{desde:'2024-02-29',hasta:'2024-03-01',actor:'9007199254740993',modulo:'M01',accion:'INICIO_SESION',recurso:'SIN_RECURSO',resultado:'FALLIDO',canal:'WEB',pagina:2});for(const q of [{desde:'2026-02-29'},{desde:'2026-05-01',hasta:'2026-04-01'},{desde:'0000-01-01'},{modulo:'M03'},{canal:'IA'},{accion:'DELETE'},{resultado:'OTRO'},{recurso:'PRIVADO'},{actor:'1 OR 1=1'},{pagina:'501'},{pagina:['1']},{sql:'SELECT'}])assert.equal(auditFilters(q),undefined);assert.equal(auditFilters({actor:'DESCONOCIDO'}).actor,'DESCONOCIDO');});
test('auditoría: identificadores bigint sin redondear',()=>{assert.ok(auditId('9223372036854775807'));for(const v of ['9223372036854775808','01','0','-1','1.5',1])assert.equal(auditId(v),false);});
