// Solo entorno beta. Las pruebas de escritura requieren un fixture explícito no protegido.
import test from 'node:test';
import assert from 'node:assert/strict';
const correo=process.env.BETA_DIRECTOR_EMAIL,contrasena=process.env.BETA_DIRECTOR_PASSWORD;
if(!correo||!contrasena)throw Error('Configurar credenciales del Director ficticio');
const req=(path,method='GET',token='',body)=>fetch('http://127.0.0.1:3000/api/cuenta/'+path,{method,headers:{...(token?{Authorization:'Bearer '+token}:{}),...(body?{'Content-Type':'application/json'}:{})},...(body?{body:JSON.stringify(body)}:{}),signal:AbortSignal.timeout(20000)});
const snapshot=({identificador,estado,roles})=>({identificador,estado,roles});
test('administración de personal: autorización, confirmación, protección y concurrencia',async()=>{
 assert.equal((await req('administracion/39')).status,401);
 const login=await req('sesion','POST','',{correo,contrasena});assert.equal(login.status,200);const {token,perfil}=await login.json();
 try{
  const path='administracion/'+perfil.id;const response=await req(path,'GET',token);assert.equal(response.status,200);const {cuenta,roles,editar,asignar}=await response.json();assert.ok(cuenta.protegido&&editar&&asignar);
  const anterior=snapshot(cuenta);const patch=(path,accion,data={})=>req(path,'PATCH',token,{anterior,accion,confirmar:true,...data});
  assert.equal((await patch(path,'ESTADO',{estado:'INACTIVA'})).status,403);
  assert.equal((await patch(path,'ROLES',{roles:['DIRECTOR']})).status,400);
  assert.equal((await patch(path,'IDENTIFICADOR',{identificador:anterior.identificador+'X',confirmar:false})).status,400);
  assert.equal((await patch(path,'IDENTIFICADOR',{identificador:anterior.identificador+'X',anterior:{...anterior,identificador:'SNAPSHOT-OBSOLETO'}})).status,409);
  if(process.env.BETA_STAFF_WRITE==='1'){
   const id=process.env.BETA_STAFF_FIXTURE_ID;assert.ok(id&&id!==perfil.id,'Se necesita fixture explícito no protegido');const p='administracion/'+id;
   const read=async()=>{const r=await req(p,'GET',token);assert.equal(r.status,200);return (await r.json()).cuenta;};
   let actual=await read();assert.ok(!actual.protegido&&actual.estado==='ACTIVA','Fixture activo no protegido');const original=snapshot(actual);
   const available=roles.filter(r=>!r.protegido&&r.estado==='ACTIVO').map(r=>r.codigo);assert.ok(available.length);
   assert.ok(original.roles.length&&original.roles.every(r=>available.includes(r)),'Fixture debe tener roles válidos');
   const update=async(accion,data)=>{const r=await req(p,'PATCH',token,{anterior:snapshot(await read()),accion,confirmar:true,...data});assert.equal(r.status,200);return read();};
   const alternative=available.find(r=>!original.roles.includes(r));assert.ok(alternative,'Fixture debe admitir otro rol');
   try{
    actual=await update('ROLES',{roles:[...original.roles,alternative]});assert.ok(actual.roles.includes(alternative));
    actual=await update('ESTADO',{estado:'INACTIVA'});assert.equal(actual.estado,'INACTIVA');
    actual=await update('ESTADO',{estado:'ACTIVA'});assert.equal(actual.estado,'ACTIVA');
   }finally{
    actual=await read();if(actual.estado==='INACTIVA')actual=await update('ESTADO',{estado:'ACTIVA'});
    if(JSON.stringify([...actual.roles].sort())!==JSON.stringify([...original.roles].sort()))await update('ROLES',{roles:original.roles});
   }
  }
 }finally{await req('salir','POST',token);}
});
