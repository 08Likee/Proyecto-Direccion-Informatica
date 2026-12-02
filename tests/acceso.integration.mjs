// Prueba HTTP contra backend local y una cuenta ficticia de la semilla 002. No ejecutar con cuentas reales.
import assert from 'node:assert/strict';
import test from 'node:test';
const password=process.env.BETA_TEST_PASSWORD;
if(!password)throw new Error('Configurar BETA_TEST_PASSWORD solo con la credencial de la semilla ficticia');
const base='http://127.0.0.1:3000/api/cuenta/';
const req=(path,method='GET',token='',body)=>fetch(base+path,{method,headers:{...(token?{Authorization:'Bearer '+token}:{}),...(body?{'Content-Type':'application/json'}:{})},...(body?{body:JSON.stringify(body)}:{}),signal:AbortSignal.timeout(15000)});
test('CU03 — acceso real, aislamiento, preferencias, revocación de sesión',async()=>{
 assert.equal((await req('perfil')).status,401);
 assert.equal((await req('auditoria')).status,401);
 assert.equal((await req('auditoria/1')).status,401);
 assert.equal((await req('sesion','POST','',{correo:'cu03-beta@example.invalid',contrasena:password+'!'})).status,401);
 const login=await req('sesion','POST','',{correo:'cu03-beta@example.invalid',contrasena:password});assert.equal(login.status,200);const {token,perfil}=await login.json();assert.equal(perfil.identificador,'TEST-CU03-BETA');assert.equal(perfil.hash,undefined);assert.equal(perfil.hash_contrasena,undefined);assert.match(token,/^[A-Za-z0-9_-]{43}$/);
 try{
  assert.equal((await req('auditoria','GET',token)).status,403);
  assert.equal((await req('roles','GET',token)).status,403);
  assert.equal((await req('roles','POST',token,{nombre:'No autorizado',descripcion:'',permisos:[],confirmar:true})).status,403);
  assert.equal((await req('auditoria/1','GET',token)).status,403);
  const own=await req('perfil','GET',token);assert.equal(own.status,200);assert.equal((await own.json()).id,perfil.id);
  assert.equal((await req('perfil','PATCH',token,{nombreVisible:'Otro',idCuenta:'1'})).status,400);
  assert.equal((await req('preferencias','PATCH',token,{idioma:'fr',tema:'CLARO'})).status,400);
  const updated=await req('preferencias','PATCH',token,{idioma:perfil.idioma==='es'?'en':'es',tema:perfil.tema==='OSCURO'?'CLARO':'OSCURO'});assert.equal(updated.status,200);assert.notEqual((await updated.json()).tema,perfil.tema);
 }finally{await req('preferencias','PATCH',token,{idioma:perfil.idioma,tema:perfil.tema});const logout=await req('salir','POST',token);assert.equal(logout.status,200);}
 assert.equal((await req('perfil','GET',token)).status,401);
});
