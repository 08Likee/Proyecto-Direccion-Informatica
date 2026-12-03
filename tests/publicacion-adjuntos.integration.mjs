// No writes without explicit opt-in. Uses fictitious public content, then withdraws it.
import test from 'node:test';import assert from 'node:assert/strict';import {randomUUID} from 'node:crypto';
const {BETA_DIRECTOR_EMAIL:correo,BETA_DIRECTOR_PASSWORD:contrasena}=process.env;
if(!correo||!contrasena)throw Error('Configurar Director de pruebas');
const root='http://127.0.0.1:3000/api/';
const req=(path,method='GET',token='',body)=>fetch(root+path,{method,headers:{...(token?{Authorization:'Bearer '+token}:{}),...(body?{'Content-Type':'application/json'}:{})},...(body?{body:JSON.stringify(body)}:{}),signal:AbortSignal.timeout(20000)});
test('adjuntos públicos: borrador privado, revisión, archivo exacto, sustitución y retiro',async()=>{
 assert.equal((await req('servicios/resultados/periodos')).status,401);assert.equal((await req('servicios/publicaciones/1/adjuntos/1')).status,401);
 const login=await req('cuenta/sesion','POST','',{correo,contrasena});assert.ok(login.ok);const {token}=await login.json();let published;let revision;
 const p='servicios/publicaciones/';
 try{
  assert.ok((await req('servicios/resultados/periodos','GET',token)).ok);assert.equal((await req('servicios/resultados/candidatos?tipo=PPA&periodo=1&modalidad=AMBAS','GET',token)).status,400);
  if(process.env.BETA_PUBLICACION_WRITE!=='1')return;
  const created=await req('servicios/publicaciones','POST',token,{datos:{tipo:'COMUNICADO',titulo:'PRUEBA FICTICIA '+randomUUID(),contenido:'Contenido de prueba sin validez institucional.'},confirmado:true});assert.equal(created.status,201);const {id}=await created.json();
  const bytes=Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jP4sAAAAASUVORK5CYII=','base64');
  const upload=rev=>fetch(root+p+id+'/adjuntos',{method:'POST',headers:{Authorization:'Bearer '+token,'Content-Type':'application/octet-stream','x-beta-nombre':'prueba.png','x-beta-confirmado':'true','x-beta-revision':String(rev)},body:bytes,signal:AbortSignal.timeout(20000)});
  assert.equal((await upload(2)).status,409);const up=await upload(1);assert.equal(up.status,201);const {archivo}=await up.json();
  const priv=p+id+'/adjuntos/'+archivo, pub='publicaciones/'+id+'/adjuntos/'+archivo;
  assert.equal((await req(pub)).status,404);const own=await req(priv,'GET',token);assert.equal(own.status,200);assert.deepEqual(Buffer.from(await own.arrayBuffer()),bytes);
  assert.equal((await req(p+id+'/publicar','POST',token,{revision:1,confirmado:true})).status,409);assert.equal((await req(p+id+'/publicar','POST',token,{revision:2,confirmado:true})).status,201);published=id;revision=2;
  const publicFile=await req(pub);assert.equal(publicFile.status,200);assert.match(publicFile.headers.get('cache-control')??'',/no-store/);assert.deepEqual(Buffer.from(await publicFile.arrayBuffer()),bytes);
  const detail=await req('publicaciones/'+id);assert.equal(detail.status,200);const data=await detail.json();assert.equal(data.adjuntos[0].id,archivo);assert.ok(!JSON.stringify(data).includes('beta-privado:'));
  const next=await req(p+id+'/version','POST',token,{revision:2,confirmado:true});assert.equal(next.status,201);const version=(await next.json()).id;assert.equal((await req('publicaciones/'+version+'/adjuntos/'+archivo)).status,404);assert.equal((await req(pub)).status,200);
  assert.equal((await req(p+version+'/publicar','POST',token,{revision:1,confirmado:true})).status,201);published=version;revision=1;assert.equal((await req(pub)).status,404);assert.equal((await req('publicaciones/'+version+'/adjuntos/'+archivo)).status,404);
  assert.equal((await req(p+version+'/retirar','POST',token,{revision:1,confirmado:true})).status,201);published=undefined;assert.equal((await req('publicaciones/'+version)).status,404);
 }finally{try{if(published)await req(p+published+'/retirar','POST',token,{revision,confirmado:true});}finally{await req('cuenta/salir','POST',token);}}
});
