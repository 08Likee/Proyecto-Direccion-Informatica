// Requiere backend local, migración 006 y Director ficticio. No imprime credenciales ni tokens.
// Por defecto solo lectura y rechazos. BETA_ROLES_WRITE=1 crea un rol ficticio permanente (la BD conserva roles).
import test from 'node:test';
import assert from 'node:assert/strict';
import {randomUUID} from 'node:crypto';
const correo=process.env.BETA_DIRECTOR_EMAIL,contrasena=process.env.BETA_DIRECTOR_PASSWORD;
if(!correo||!contrasena)throw Error('Configurar credenciales del Director de pruebas mediante variables temporales');
const base='http://127.0.0.1:3000/api/cuenta/';
const req=(path,method='GET',token='',body)=>fetch(base+path,{method,headers:{...(token?{Authorization:'Bearer '+token}:{}),...(body?{'Content-Type':'application/json'}:{})},...(body?{body:JSON.stringify(body)}:{}),signal:AbortSignal.timeout(20000)});
test('roles: consulta, denegación, catálogo y protección del Director',async()=>{
 assert.equal((await req('roles')).status,401);
 const login=await req('sesion','POST','',{correo,contrasena});assert.equal(login.status,200);const {token,perfil}=await login.json();assert.ok(perfil.roles.includes('DIRECTOR'));
 try{
  const response=await req('roles','GET',token);assert.equal(response.status,200);const {roles,permisos}=await response.json();const protectedRole=roles.find(r=>r.protegido);assert.ok(protectedRole);assert.equal(roles.filter(r=>r.tipo==='PREDEFINIDO').length,3);
  const reserved=permisos.find(p=>p.reservado);assert.ok(reserved);
  assert.equal((await req('roles','POST',token,{nombre:'Prueba',descripcion:'',permisos:[reserved.id],confirmar:true})).status,400);
  assert.equal((await req('roles','POST',token,{nombre:'Prueba',descripcion:'',permisos:[],confirmar:false})).status,400);
  assert.equal((await req(`roles/${protectedRole.id}/permisos`,'PATCH',token,{anteriores:protectedRole.permisos,permisos:[],confirmar:true})).status,403);
  if(process.env.BETA_ROLES_WRITE==='1'){
   const available=permisos.find(p=>p.disponible&&!p.reservado);assert.ok(available);
   const name='Prueba automatizada '+randomUUID();const input={nombre:name,descripcion:'Fixture de integración',permisos:[available.id],confirmar:true};
   const created=await req('roles','POST',token,input);assert.equal(created.status,201);const {id}=await created.json();
   assert.equal((await req('roles','POST',token,input)).status,409);
   assert.equal((await req(`roles/${id}/permisos`,'PATCH',token,{anteriores:[],permisos:[],confirmar:true})).status,409);
   assert.equal((await req(`roles/${id}/permisos`,'PATCH',token,{anteriores:[available.id],permisos:[],confirmar:true})).status,200);
   const actual=await req('roles','GET',token);assert.equal(actual.status,200);assert.deepEqual((await actual.json()).roles.find(r=>r.id===id).permisos,[]);
  }
 }finally{await req('salir','POST',token);}
});
