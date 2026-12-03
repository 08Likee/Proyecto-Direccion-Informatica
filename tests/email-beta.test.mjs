import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {parseEmailChange,parseEmailVerification,EMAIL_SECONDS} from '../backend/src/packages/pk01-usuarios-seguridad/business/email.model.ts';
import {nuevoToken} from '../backend/src/packages/pk01-usuarios-seguridad/business/access.model.ts';
const body={operacion:'SOLICITAR',anterior:'anterior@example.invalid',pendiente:null,correo:' Nuevo@example.invalid ',motivo:'Corrección institucional',confirmar:true};
test('correo: rectificación normalizada, confirmación y motivo obligatorios',()=>{
 assert.equal(parseEmailChange(body)?.correo,'nuevo@example.invalid');
 for(const data of [{...body,confirmar:false},{...body,motivo:' '},{...body,correo:body.anterior},{...body,correo:'x\u0000@y.z'},{...body,id:'39'},{...body,pendiente:'x'}])assert.equal(parseEmailChange(data),undefined);
});
test('correo: cancelar o reemitir solamente con instantánea válida',()=>{
 const pending={...body,pendiente:'nuevo@example.invalid'};
 assert.ok(parseEmailChange(pending));assert.ok(parseEmailChange({...pending,operacion:'CANCELAR',correo:null}));
 assert.equal(parseEmailChange({...body,operacion:'CANCELAR',correo:null}),undefined);
 assert.equal(parseEmailChange({...pending,operacion:'CANCELAR'}),undefined);
});
test('correo: verificación exige enlace y credencial exacta, nunca identidad del cliente',()=>{
 const data={token:nuevoToken(),correo:'Nuevo@example.invalid',contrasena:'  credencial exacta  '};
 assert.equal(parseEmailVerification(data)?.contrasena,data.contrasena);assert.equal(parseEmailVerification(data)?.correo,'nuevo@example.invalid');
 for(const x of [{...data,token:'corto'},{...data,contrasena:''},{...data,id:'39'},{...data,contrasena:'a'.repeat(1025)}])assert.equal(parseEmailVerification(x),undefined);
 assert.equal(EMAIL_SECONDS,86400);
});
test('correo: comprobaciones estáticas de actualización, consumo y revocación',()=>{
 const r=readFileSync(new URL('../backend/src/packages/pk01-usuarios-seguridad/data/access.repository.ts',import.meta.url),'utf8');
 assert.match(r,/AND hash_contrasena=\$4 AND lower\(btrim\(correo_institucional\)\)=\$5/);
 assert.match(r,/tipo_token='VERIFICACION_CORREO' AND correo_destino=\$3 AND fecha_consumo IS NULL AND fecha_revocacion IS NULL AND fecha_expiracion>clock_timestamp\(\)/);
 assert.match(r,/correo_institucional=\$2,correo_pendiente_verificacion=NULL,correo_verificado_en=greatest/);
 assert.match(r,/motivo_revocacion='CAMBIO_CORREO'/);
 const sql=readFileSync(new URL('../database/migrations/015_verificacion_correo_beta.sql',import.meta.url),'utf8');
 assert.match(sql,/GRANT UPDATE\(correo_institucional,correo_pendiente_verificacion\)/);assert.match(sql,/COMMIT;/);
});

test('correo y fotografía: las operaciones tienen filtros de auditoría M01',async()=>{
 const {auditFilters}=await import('../backend/src/packages/pk01-usuarios-seguridad/business/audit.model.ts');
 for(const accion of ['SOLICITAR_CORREO','CANCELAR_CORREO','CONFIRMAR_CORREO','CAPTURA_VERIFICACION_CORREO','CAMBIO_FOTOGRAFIA','RETIRAR_FOTOGRAFIA'])assert.equal(auditFilters({accion})?.accion,accion);
});
test('correo: el buzón local distingue la verificación de la recuperación',async()=>{
 const {captureBetaMail}=await import('../backend/src/infrastructure/mail/beta-mail.ts');const {mkdtemp,readdir,readFile,rm}=await import('node:fs/promises');const {tmpdir}=await import('node:os');const {join}=await import('node:path');const d=await mkdtemp(join(tmpdir(),'di-email-'));const before=process.env.DI_BETA_MAIL_CAPTURE;const token=nuevoToken();try{process.env.DI_BETA_MAIL_CAPTURE='1';await captureBetaMail({correo:'nuevo@example.invalid',tipo:'VERIFICACION_CORREO',token},d);const files=await readdir(d);assert.equal(files.length,1);const msg=await readFile(join(d,files[0]),'utf8');assert.ok(msg.includes('NO ENVIADO POR CORREO'));assert.ok(msg.includes('#flujo=VERIFICACION_CORREO&token='+token));}finally{if(before===undefined)delete process.env.DI_BETA_MAIL_CAPTURE;else process.env.DI_BETA_MAIL_CAPTURE=before;await rm(d,{recursive:true,force:true});}
});
