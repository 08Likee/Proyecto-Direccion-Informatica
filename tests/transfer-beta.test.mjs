import test from 'node:test';
import assert from 'node:assert/strict';
import {parseTransfer,transferRequiresDirector} from '../backend/src/packages/pk01-usuarios-seguridad/business/transfer.model.ts';
import {readFileSync} from 'node:fs';
const base={id:'9223372036854775807',actual:'  Exacta!  ',confirmar:true};
test('transferencia: inicio explícito, correo revisado y contraseña exacta',()=>{
 assert.deepEqual(parseTransfer({...base,operacion:'INICIAR',correo:' Persona@Ejemplo.test '}),{id:base.id,actual:base.actual,operacion:'INICIAR',correo:'persona@ejemplo.test',motivo:null});
 for(const bad of [{confirmar:false},{id:'9223372036854775808'},{id:3},{correo:'x'},{actual:''},{actor:'1'}]) assert.equal(parseTransfer({...base,operacion:'INICIAR',correo:'a@b.test',...bad}),undefined);
});
test('transferencia: aceptación y rechazo no admiten identidad ni destino de cliente',()=>{
 for(const operacion of ['ACEPTAR','RECHAZAR']) {assert.equal(parseTransfer({...base,operacion}).operacion,operacion);assert.equal(parseTransfer({...base,operacion,correo:'a@b.test'}),undefined);assert.equal(parseTransfer({...base,operacion,actor:'1'}),undefined);}
 assert.equal(parseTransfer({...base,operacion:'EXTRAORDINARIA'}),undefined);
});
test('transferencia: cancelación requiere motivo válido y titularidad',()=>{
 assert.equal(parseTransfer({...base,operacion:'CANCELAR',motivo:'  Cambio confirmado '}).motivo,'Cambio confirmado');
 for(const motivo of ['', '  ', 'a\n', 'x'.repeat(1001)])assert.equal(parseTransfer({...base,operacion:'CANCELAR',motivo}),undefined);
 assert.equal(transferRequiresDirector('INICIAR'),true);assert.equal(transferRequiresDirector('CANCELAR'),true);assert.equal(transferRequiresDirector('ACEPTAR'),false);assert.equal(transferRequiresDirector('RECHAZAR'),false);
});
test('transferencia: migración no concede DML directo y conserva restricciones diferidas',()=>{
 const sql=readFileSync(new URL('../database/migrations/014_transferencia_titularidad_beta.sql',import.meta.url),'utf8');
 assert.match(sql,/pg_advisory_xact_lock\(20261126,101\)/);assert.match(sql,/actor<>solicitud\.id_cuenta_nuevo_titular/);assert.match(sql,/SET CONSTRAINTS seguridad\.trg_titularidad_final_asignacion,seguridad\.trg_titularidad_final_transferencia IMMEDIATE/);assert.match(sql,/REVOKE ALL ON FUNCTION .* FROM PUBLIC/);assert.doesNotMatch(sql,/GRANT (?:INSERT|UPDATE|DELETE).* ON seguridad\.(?:asignacion_rol|transferencia_titularidad)/i);
});
