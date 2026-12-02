// Ejecutar contra backend beta aislado. Sin escrituras documentales por defecto.
// BETA_CORRESPONDENCE_WRITE=1 crea tres registros ficticios permanentes y actuaciones auditadas.
import test from 'node:test';
import assert from 'node:assert/strict';
import {randomUUID} from 'node:crypto';
const correo=process.env.BETA_DIRECTOR_EMAIL,contrasena=process.env.BETA_DIRECTOR_PASSWORD;
if(!correo||!contrasena)throw Error('Configurar credenciales del Director de pruebas');
const base='http://127.0.0.1:3000/api/';
const req=(path,method='GET',token='',body)=>fetch(base+path,{method,headers:{...(token?{Authorization:'Bearer '+token}:{}),...(body?{'Content-Type':'application/json'}:{})},...(body?{body:JSON.stringify(body)}:{}),signal:AbortSignal.timeout(20000)});
test('correspondencia: autorización, filtros y seguimiento real',async()=>{
 assert.equal((await req('correspondencia')).status,401);
 const login=await req('cuenta/sesion','POST','',{correo,contrasena});assert.equal(login.status,200);const {token,perfil}=await login.json();
 try{assert.ok(perfil.roles.includes('DIRECTOR'));const list=await req('correspondencia?pagina=1','GET',token);assert.equal(list.status,200);assert.ok(Array.isArray((await list.json()).registros));assert.equal((await req('correspondencia?pagina=0','GET',token)).status,400);assert.equal((await req('correspondencia','POST',token,{})).status,400);
 if(process.env.BETA_CORRESPONDENCE_WRITE!=='1')return;
 const ref='TEST-'+randomUUID();const fecha=new Intl.DateTimeFormat('en-CA',{timeZone:'America/La_Paz',year:'numeric',month:'2-digit',day:'2-digit'}).format(new Date());
 const v={sentido:'ENTRANTE',tipo:'OFICIO',referencia:ref,asunto:'PRUEBA AUTOMATIZADA',fecha,remitente:'Prueba origen',destinatario:'Prueba destino',modalidad:null,requiereRespuesta:true,confirmado:true,coincidencias:[]};
 const create=async body=>{const r=await req('correspondencia','POST',token,body);assert.equal(r.status,201);return (await r.json()).id};
 const main=await create(v);const duplicate=await req('correspondencia','POST',token,v);assert.equal(duplicate.status,409);assert.deepEqual((await duplicate.json()).coincidencias,[main]);
 const reminder=await create({...v,referencia:ref+'-R',requiereRespuesta:false});const reply=await create({...v,referencia:ref+'-A',sentido:'SALIENTE',requiereRespuesta:false});
 const action=async(tipo,relacionada)=>req(`correspondencia/${main}/actuaciones`,'POST',token,{tipo,fecha,observacion:null,relacionada,confirmado:true});
 assert.equal((await action('REITERACION',reminder)).status,201);assert.equal((await (await req('correspondencia/'+main,'GET',token)).json()).registro.situacion,'PENDIENTE');assert.equal((await action('RESPUESTA',reply)).status,201);assert.equal((await (await req('correspondencia/'+main,'GET',token)).json()).registro.situacion,'RESPONDIDA');assert.equal((await action('RESPUESTA',reply)).status,409);
 }finally{await req('cuenta/salir','POST',token);}
});
