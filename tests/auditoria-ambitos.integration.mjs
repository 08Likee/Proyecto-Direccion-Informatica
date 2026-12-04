// Lectura exclusivamente; opcionalmente usar una cuenta ficticia con permiso M02 y sin M01/M04.
import test from 'node:test';import assert from 'node:assert/strict';
const base='http://127.0.0.1:3000/api/';
const req=(path,method='GET',token='',body)=>fetch(base+path,{method,headers:{...(token?{Authorization:'Bearer '+token}:{}),...(body?{'Content-Type':'application/json'}:{})},...(body?{body:JSON.stringify(body)}:{}),signal:AbortSignal.timeout(20000)});
const {BETA_DIRECTOR_EMAIL:correo,BETA_DIRECTOR_PASSWORD:contrasena,BETA_AUDIT_M02_EMAIL:emailM02,BETA_AUDIT_M02_PASSWORD:passwordM02}=process.env;
if(!correo||!contrasena)throw Error('Configurar Director de pruebas');
async function login(email,password){const r=await req('cuenta/sesion','POST','',{correo:email,contrasena:password});assert.equal(r.status,200);return (await r.json()).token;}
function verify(data,scopes){assert.deepEqual(data.modulos,scopes);assert.ok(data.eventos.every(e=>scopes.includes(e.modulo)));for(const e of data.eventos)for(const k of ['id_recurso','datos_nuevos','datos_anteriores','motivo','hash_contrasena','referencia_almacenamiento'])assert.equal(Object.hasOwn(e,k),false);}
test('auditoría: ámbitos, filtros, detalle y metadatos sin secretos',async()=>{
 assert.equal((await req('cuenta/auditoria')).status,401);const t=await login(correo,contrasena);let security;
 try{const all=await req('cuenta/auditoria','GET',t);assert.equal(all.status,200);const profile=await req('cuenta/perfil','GET',t);assert.equal(profile.status,200);const rights=(await profile.json()).permisos;const scopes=['M01','M02','M04','M05'].filter(m=>rights.includes('CU04_CONSULTAR_AUDITORIA_'+m+'_BETA'));for(const m of ['M01','M02','M04'])assert.ok(scopes.includes(m));verify(await all.json(),scopes);
 for(const m of scopes){const r=await req('cuenta/auditoria?modulo='+m,'GET',t);assert.equal(r.status,200);const data=await r.json();verify(data,scopes);assert.ok(data.eventos.every(e=>e.modulo===m));if(m==='M01')security=data.eventos[0]?.id;if(data.eventos.length){const d=await req('cuenta/auditoria/'+data.eventos[0].id,'GET',t);assert.equal(d.status,200);assert.equal((await d.json()).modulo,m);}}
 assert.equal((await req('cuenta/auditoria?modulo=M03','GET',t)).status,400);
 if(emailM02&&passwordM02){const restricted=await login(emailM02,passwordM02);try{const r=await req('cuenta/auditoria','GET',restricted);assert.equal(r.status,200);verify(await r.json(),['M02']);assert.equal((await req('cuenta/auditoria?modulo=M01','GET',restricted)).status,403);assert.equal((await req('cuenta/auditoria?modulo=M04','GET',restricted)).status,403);if(security)assert.equal((await req('cuenta/auditoria/'+security,'GET',restricted)).status,403);}finally{await req('cuenta/salir','POST',restricted);}}
 }finally{await req('cuenta/salir','POST',t);}
});
