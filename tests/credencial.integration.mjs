// Solo backend local, cuenta ficticia CU03 de semilla 002 y migración 003 aplicada.
import test from 'node:test';
import assert from 'node:assert/strict';
import {randomBytes} from 'node:crypto';
import {nuevaCredencialValida} from '../backend/src/packages/pk01-usuarios-seguridad/business/access.model.ts';
const password=process.env.BETA_TEST_PASSWORD;
if(!nuevaCredencialValida(password))throw new Error('La contraseña ficticia inicial debe cumplir la política beta para restaurarla al terminar');
const base='http://127.0.0.1:3000/api/cuenta/';
const req=(path,method='GET',token='',body)=>fetch(base+path,{method,headers:{...(token?{Authorization:'Bearer '+token}:{}),...(body?{'Content-Type':'application/json'}:{})},...(body?{body:JSON.stringify(body)}:{}),signal:AbortSignal.timeout(15000)});
async function login(p){const res=await req('sesion','POST','',{correo:'cu03-beta@example.invalid',contrasena:p});assert.equal(res.status,200);const result=await res.json();assert.equal(result.perfil.identificador,'TEST-CU03-BETA');return result.token;}
test('CU03 cambio real de credencial, revocación y rechazo de consulta CU01 sin permiso',async()=>{
 const nueva=randomBytes(32).toString('base64url')+'Aa1!';const a=await login(password);const b=await login(password);let changed=false;let c='';
 try{
  assert.equal((await req('administracion')).status,401);assert.equal((await req('administracion','GET',a)).status,403);
  assert.equal((await req('contrasena','POST',a,{actual:password,nueva,confirmacion:'diferente'})).status,400);
  assert.equal((await req('contrasena','POST',a,{actual:'incorrecta',nueva,confirmacion:nueva})).status,403);
  assert.equal((await req('perfil','GET',a)).status,200);
  const response=await req('contrasena','POST',a,{actual:password,nueva,confirmacion:nueva});assert.equal(response.status,200);changed=true;
  assert.equal((await req('perfil','GET',a)).status,401);assert.equal((await req('perfil','GET',b)).status,401);
  assert.equal((await req('sesion','POST','',{correo:'cu03-beta@example.invalid',contrasena:password})).status,401);
  c=await login(nueva);
 }finally{
  if(changed){try{if(!c)c=await login(nueva);const restored=await req('contrasena','POST',c,{actual:nueva,nueva:password,confirmacion:password});assert.equal(restored.status,200,'Restauración de credencial ficticia fallida; revisar fixture aislado');}catch{throw new Error('No se pudo restaurar la credencial ficticia; revisar fixture aislado antes de reintentar');}}
  else{await req('salir','POST',a);await req('salir','POST',b);}
 }
 const restoredToken=await login(password);assert.equal((await req('salir','POST',restoredToken)).status,200);
});
