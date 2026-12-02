import test from 'node:test';
import assert from 'node:assert/strict';
import { mkdtemp, readdir, readFile, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { parseNewStaff, parseRecovery, parseRedemption, confirmed, invitationSeconds } from '../backend/src/packages/pk01-usuarios-seguridad/business/invitation.model.ts';
import { nuevoToken, tokenHash, nuevaCredencialValida } from '../backend/src/packages/pk01-usuarios-seguridad/business/access.model.ts';
import { captureBetaMail } from '../backend/src/infrastructure/mail/beta-mail.ts';
const data={nombre:'Ana María Pérez',correo:' ANA@example.invalid ',identificador:'00012-SC',rol:'PERSONAL_APOYO',confirmar:true};
test('alta por invitación conserva ceros, normaliza correo y exige revisión',()=>{
 assert.deepEqual(parseNewStaff(data),{nombre:'Ana María Pérez',correo:'ana@example.invalid',identificador:'00012-SC',rol:'PERSONAL_APOYO'});
 for(const x of [{...data,nombre:'Ana 123'},{...data,rol:'DIRECTOR'},{...data,confirmar:false},{...data,contrasena:'no permitida'},{...data,identificador:'\t'},{...data,correo:'mal'}])assert.equal(parseNewStaff(x),undefined);
});
test('reemitir exige confirmación sin campos adicionales',()=>{assert.ok(confirmed({confirmar:true}));assert.ok(!confirmed({confirmar:true,token:'inventado'}));assert.ok(!confirmed({confirmar:false}));});
test('recuperación acepta correo, no id ni campos de identidad del cliente',()=>{assert.equal(parseRecovery({correo:' A@example.invalid '}),'a@example.invalid');assert.equal(parseRecovery({correo:'A@example.invalid',id:'1'}),undefined);});
test('canje exige tipo, token aleatorio, correo y confirmación exacta; mantiene política de 10 caracteres',()=>{
 const body={tipo:'ACTIVACION',token:nuevoToken(),correo:'A@example.invalid',contrasena:'Ejemplo20!',confirmacion:'Ejemplo20!'};
 assert.equal(parseRedemption(body)?.correo,'a@example.invalid');assert.ok(nuevaCredencialValida(body.contrasena));
 for(const x of [{...body,tipo:'OTRO'},{...body,token:'corto'},{...body,confirmacion:'diferente'},{...body,id:'1'}])assert.equal(parseRedemption(x),undefined);
 assert.ok(!nuevaCredencialValida('abc'));assert.equal(tokenHash(body.token).length,64);assert.notEqual(tokenHash(body.token),body.token);
});
test('vigencia beta diferenciada de activación y recuperación',()=>{assert.equal(invitationSeconds('ACTIVACION'),86400);assert.equal(invitationSeconds('RECUPERACION'),1800);});
test('buzón local requiere opt-in y genera mensaje individual sin red ni salida de consola',async()=>{
 const dir=await mkdtemp(join(tmpdir(),'di-mail-test-'));const old=process.env.DI_BETA_MAIL_CAPTURE;const token=nuevoToken();
 try{delete process.env.DI_BETA_MAIL_CAPTURE;await assert.rejects(captureBetaMail({correo:'a@example.invalid',tipo:'ACTIVACION',token},dir));assert.deepEqual(await readdir(dir),[]);process.env.DI_BETA_MAIL_CAPTURE='1';await captureBetaMail({correo:'a@example.invalid',tipo:'ACTIVACION',token},dir);const files=await readdir(dir);assert.equal(files.length,1);const msg=await readFile(join(dir,files[0]),'utf8');assert.ok(msg.includes('NO ENVIADO POR CORREO'));assert.ok(msg.includes('http://127.0.0.1:5173/#flujo=ACTIVACION&token='+token));}
 finally{if(old===undefined)delete process.env.DI_BETA_MAIL_CAPTURE;else process.env.DI_BETA_MAIL_CAPTURE=old;await rm(dir,{recursive:true,force:true});}
});
