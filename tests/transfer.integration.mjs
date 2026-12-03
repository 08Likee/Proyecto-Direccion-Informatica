// Backend local y cuentas ficticias activas/verificadas. Por defecto no altera titularidad.
import test from 'node:test';
import assert from 'node:assert/strict';
const directorEmail=process.env.BETA_DIRECTOR_EMAIL,directorPassword=process.env.BETA_DIRECTOR_PASSWORD;
const recipientEmail=process.env.BETA_TRANSFER_EMAIL,recipientPassword=process.env.BETA_TRANSFER_PASSWORD;
const base='http://127.0.0.1:3000/api/cuenta/';
const request=(path,method='GET',token='',body)=>fetch(base+path,{method,headers:{...(token?{Authorization:'Bearer '+token}:{}),...(body?{'Content-Type':'application/json'}:{})},...(body?{body:JSON.stringify(body)}:{}),signal:AbortSignal.timeout(20000)});
const notices=token=>fetch('http://127.0.0.1:3000/api/servicios/avisos',{headers:{Authorization:'Bearer '+token},signal:AbortSignal.timeout(20000)});
async function assertNotice(token,id,tipo){const res=await notices(token);assert.equal(res.status,200);const list=await res.json();const row=list.registros.find(x=>x.categoria==='transferencia'&&x.recurso===id&&x.tipo===tipo);assert.ok(row,'Aviso propio de transferencia no encontrado');assert.ok(Array.isArray(row.correo));}
async function login(correo,contrasena){const r=await request('sesion','POST','',{correo,contrasena});assert.equal(r.status,200);return r.json();}
test('transferencia: aislamiento, rechazo y cancelación opcionales; nunca acepta automáticamente',async()=>{
 assert.ok(directorEmail&&directorPassword&&recipientEmail&&recipientPassword,'Configurar dos cuentas ficticias mediante variables temporales');
 assert.equal((await request('transferencias')).status,401);
 const d=await login(directorEmail,directorPassword);let e;
 try{
  e=await login(recipientEmail,recipientPassword);assert.ok(d.perfil.roles.includes('DIRECTOR'));assert.ok(!e.perfil.roles.includes('DIRECTOR'));
  const own=await request('transferencias','GET',e.token);assert.equal(own.status,200);const ownData=await own.json();assert.equal(ownData.director,false);assert.deepEqual(ownData.candidatos,[]);
  const list=await request('transferencias','GET',d.token);assert.equal(list.status,200);const data=await list.json();assert.equal(data.director,true);const candidate=data.candidatos.find(c=>c.id===e.perfil.id);assert.ok(candidate);
  const op=(token,body)=>request('transferencias','POST',token,body);
  const body={operacion:'INICIAR',id:candidate.id,correo:candidate.correo,actual:directorPassword,confirmar:true};
  assert.equal((await op(e.token,{...body,actual:recipientPassword})).status,403);
  assert.equal((await op(d.token,{...body,confirmar:false})).status,400);
  if(process.env.BETA_TRANSFER_TEST_WRITE!=='1')return;
  assert.ok(!data.registros.some(r=>r.estado==='PENDIENTE'&&r.iniciador),'No interferir con una transferencia en curso');
  let pending;
  try{
   const r=await op(d.token,body);assert.equal(r.status,200);pending=(await r.json()).id;
   assert.equal((await op(d.token,body)).status,409);
   const recipient=await request('transferencias','GET',e.token);assert.equal(recipient.status,200);assert.ok((await recipient.json()).registros.some(x=>x.id===pending&&x.destinatario&&x.estado==='PENDIENTE'));
   assert.equal((await op(d.token,{operacion:'ACEPTAR',id:pending,actual:directorPassword,confirmar:true})).status,403);
   const rejected=await op(e.token,{operacion:'RECHAZAR',id:pending,actual:recipientPassword,confirmar:true});assert.equal(rejected.status,200);assert.equal((await rejected.json()).estado,'RECHAZADA');await assertNotice(d.token,pending,'RECHAZAR_TRANSFERENCIA');if(e.perfil.permisos.includes('AVISOS_PROPIOS_BETA')){await assertNotice(e.token,pending,'INICIAR_TRANSFERENCIA');await assertNotice(e.token,pending,'RECHAZAR_TRANSFERENCIA');}pending=undefined;
   const second=await op(d.token,body);assert.equal(second.status,200);pending=(await second.json()).id;
   const cancel=await op(d.token,{operacion:'CANCELAR',id:pending,motivo:'Cierre de fixture automatizado',actual:directorPassword,confirmar:true});assert.equal(cancel.status,200);assert.equal((await cancel.json()).estado,'CANCELADA');await assertNotice(d.token,pending,'CANCELAR_TRANSFERENCIA');if(e.perfil.permisos.includes('AVISOS_PROPIOS_BETA'))await assertNotice(e.token,pending,'CANCELAR_TRANSFERENCIA');pending=undefined;
   assert.ok((await (await request('perfil','GET',d.token)).json()).roles.includes('DIRECTOR'));
   assert.ok(!(await (await request('perfil','GET',e.token)).json()).roles.includes('DIRECTOR'));
  }finally{if(pending)await op(d.token,{operacion:'CANCELAR',id:pending,motivo:'Limpieza de fixture de integración',actual:directorPassword,confirmar:true});}
 }finally{await request('salir','POST',d.token);if(e)await request('salir','POST',e.token);}
});
