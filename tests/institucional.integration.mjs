// Escritura opt-in: deja exclusivamente historial ficticio; retira las publicaciones creadas.
import test from 'node:test';import assert from 'node:assert/strict';import {randomUUID} from 'node:crypto';
const {BETA_DIRECTOR_EMAIL:correo,BETA_DIRECTOR_PASSWORD:contrasena}=process.env;
if(!correo||!contrasena)throw Error('Configurar credenciales del Director de pruebas');
const req=(path,method='GET',token='',body)=>fetch('http://127.0.0.1:3000/api/'+path,{method,headers:{...(token?{Authorization:'Bearer '+token}:{}),...(body?{'Content-Type':'application/json'}:{})},...(body?{body:JSON.stringify(body)}:{}),signal:AbortSignal.timeout(20000)});
test('servicios: sesión, avisos propios, borrador privado, publicación exacta, sustitución y retiro',async()=>{
 assert.equal((await req('servicios/avisos')).status,401);assert.equal((await req('servicios/publicaciones')).status,401);
 const login=await req('cuenta/sesion','POST','',{correo,contrasena});assert.ok(login.ok);const {token}=await login.json();let published;
 try{const n=await req('servicios/avisos','GET',token);assert.equal(n.status,200);assert.ok(Array.isArray((await n.json()).registros));assert.equal((await req('servicios/avisos?actor=39','GET',token)).status,400);assert.equal((await req('servicios/avisos/1','PATCH',token,{leido:true,actor:'39'})).status,400);
 const path='servicios/publicaciones';assert.equal((await req(path,'GET',token)).status,200);assert.equal((await req(path,'POST',token,{datos:{tipo:'LISTADO_RESULTADOS',titulo:'Prueba',contenido:'Prueba'},confirmado:true})).status,400);
 if(process.env.BETA_PUBLICACION_WRITE!=='1')return;
 const datos={tipo:'COMUNICADO',titulo:'PRUEBA AUTOMATIZADA '+randomUUID(),contenido:'Contenido ficticio sin validez institucional.'};
 const a=await req(path,'POST',token,{datos,confirmado:true});assert.equal(a.status,201);const {id}=await a.json();assert.equal((await req('publicaciones/'+id)).status,404);
 assert.equal((await req(path+'/'+id+'/publicar','POST',token,{revision:2,confirmado:true})).status,409);assert.equal((await req(path+'/'+id+'/publicar','POST',token,{revision:1,confirmado:true})).status,201);published=id;const pub=await req('publicaciones/'+id);assert.equal(pub.status,200);assert.equal((await pub.json()).titulo,datos.titulo);
 const v=await req(path+'/'+id+'/version','POST',token,{revision:1,confirmado:true});assert.equal(v.status,201);const next=(await v.json()).id;assert.equal((await req('publicaciones/'+next)).status,404);assert.equal((await req(path+'/'+next,'PATCH',token,{datos:{...datos,contenido:'Versión corregida ficticia.'},revision:1,confirmado:true})).status,200);assert.equal((await req(path+'/'+next+'/publicar','POST',token,{revision:2,confirmado:true})).status,201);published=next;assert.equal((await req('publicaciones/'+id)).status,404);assert.equal((await req('publicaciones/'+next)).status,200);assert.equal((await req(path+'/'+next+'/retirar','POST',token,{revision:2,confirmado:true})).status,201);published=undefined;assert.equal((await req('publicaciones/'+next)).status,404);
 }finally{try{if(published)await req('servicios/publicaciones/'+published+'/retirar','POST',token,{revision:published===undefined?1:((await (await req('servicios/publicaciones','GET',token)).json()).registros.find(r=>r.id===published)?.revision??1),confirmado:true});}finally{await req('cuenta/salir','POST',token)}}
});
