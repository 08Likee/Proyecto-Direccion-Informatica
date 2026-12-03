import test from 'node:test';import assert from 'node:assert/strict';
const base=process.env.BETA_API_BASE??'http://127.0.0.1:3000/api';
const email=process.env.BETA_DIRECTOR_EMAIL,password=process.env.BETA_DIRECTOR_PASSWORD;
const req=(path,body,token)=>fetch(base+'/'+path,{method:body?'POST':'GET',headers:{...(body?{'Content-Type':'application/json'}:{}),...(token?{Authorization:'Bearer '+token}:{})},...(body?{body:JSON.stringify(body)}:{}),signal:AbortSignal.timeout(15000)});
test('push: endpoints privados, configuración acotada y denegación de destinos inválidos sin enviar', {skip:!email||!password},async()=>{
 const unauthorized=await req('servicios/push');assert.equal(unauthorized.status,401);
 const login=await req('cuenta/sesion',{correo:email,contrasena:password});assert.ok(login.ok,'Inicio de sesión fallido');const data=await login.json();const token=data.token;assert.equal(typeof token,'string');
 try{const r=await req('servicios/push',undefined,token);assert.equal(r.status,200);const cfg=await r.json();assert.equal(typeof cfg.habilitado,'boolean');assert.deepEqual(Object.keys(cfg).sort(),['clavePublica','habilitado']);if(cfg.habilitado)assert.match(cfg.clavePublica,/^[A-Za-z0-9_-]{87}$/);else assert.equal(cfg.clavePublica,null);
 const checked=await req('servicios/push/consultar',{endpoint:'https://127.0.0.1/fcm/send/test'},token);assert.ok(checked.ok);assert.deepEqual(await checked.json(),{registrado:false});
 const invalid=await req('servicios/push/registrar',{endpoint:'https://127.0.0.1/fcm/send/test',confirmar:true},token);assert.ok([400,503].includes(invalid.status));
 const noConsent=await req('servicios/push/revocar',{confirmar:false,todos:true},token);assert.equal(noConsent.status,400);}finally{await req('cuenta/salir',{},token);}
});
