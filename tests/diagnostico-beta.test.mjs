import { test } from 'node:test';
import assert from 'node:assert/strict';
import { databaseDiagnostic } from '../backend/src/infrastructure/database/database-diagnostic.ts';
test('diagnostico incluye SQLSTATE y metadatos sin mensaje o parametros',()=>{
  const result=databaseDiagnostic('abrir_sesion',{code:'42501',table:'sesion_usuario',message:'secret password',detail:'secret hash',query:'secret token',parameters:['secret']});
  assert.equal(result,'[DB-BETA] etapa=abrir_sesion codigo=42501 tabla=sesion_usuario');
});
test('diagnostico rechaza campos no validos y acepta errores sin SQLSTATE',()=>{
  assert.equal(databaseDiagnostic('leer_perfil',{code:'bad\nsecret',constraint:'x y',table:'sesion_usuario'}),'[DB-BETA] etapa=leer_perfil tabla=sesion_usuario');
  assert.equal(databaseDiagnostic('leer_perfil',new Error('secret')),'[DB-BETA] etapa=leer_perfil');
});
