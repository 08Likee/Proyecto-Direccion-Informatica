// Opt-in: creates and retains a fictitious account and audit history. Never use production.
import test from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID,randomBytes } from 'node:crypto';
import { homedir } from 'node:os';
import { join } from 'node:path';
import { readdir,readFile,unlink } from 'node:fs/promises';
const director=process.env.BETA_DIRECTOR_EMAIL,password=process.env.BETA_DIRECTOR_PASSWORD;
if(!director||!password||process.env.BETA_INVITATION_WRITE!=='1')throw Error('Requiere credenciales ficticias, backend beta con buzón local y BETA_INVITATION_WRITE=1');
const req=(path,method='GET',token='',body)=>fetch('http://127.0.0.1:3000/api/cuenta/'+path,{method,headers:{...(token?{Authorization:'Bearer '+token}:{}),...(body?{'Content-Type':'application/json'}:{})},...(body?{body:JSON.stringify(body)}:{}),signal:AbortSignal.timeout(20000)});
const dir=join(homedir(),'.di-beta-mail');
const id=randomUUID();const correo=`beta-${id}@example.invalid`;
const messages=new Set();
async function latest(tipo){
 const found=[];for(const file of await readdir(dir)){if(!file.endsWith('.txt')||messages.has(file))continue;const content=await readFile(join(dir,file),'utf8');if(!content.includes(`Para: ${correo}\n`)||!content.includes(`Tipo: ${tipo}\n`))continue;const match=/Enlace individual: (\S+)/.exec(content);if(!match)continue;const link=new URL(match[1]);const token=new URLSearchParams(link.hash.slice(1)).get('token');if(token&&/^[A-Za-z0-9_-]{43}$/.test(token)){found.push({file,token});}}
 assert.equal(found.length,1,'Debe existir un solo mensaje nuevo para el fixture');messages.add(found[0].file);return found[0].token;
}
const signIn=async(c,p)=>{const r=await req('sesion','POST','',{correo:c,contrasena:p});assert.equal(r.status,200);return (await r.json()).token;};
const redeem=(tipo,token,contrasena,other={})=>req('credencial-inicial','POST','',{tipo,token,correo,contrasena,confirmacion:contrasena,...other});
const fresh=()=>`Aa1!${randomBytes(16).toString('hex')}`;
test('alta, invitación, activación, canje único, recuperación, revocación y auditoría',async()=>{
 const admin=await signIn(director,password);let accountId;let staffToken;const p1=fresh(),p2=fresh();
 try{
  const body={nombre:'Prueba Invitación Beta',correo,identificador:'BETA-'+id,rol:'PERSONAL_APOYO',confirmar:true};
  assert.equal((await req('administracion','POST','',body)).status,401);
  assert.equal((await req('administracion','POST',admin,{...body,rol:'DIRECTOR'})).status,400);
  const r=await req('administracion','POST',admin,body);assert.equal(r.status,201);const data=await r.json();accountId=data.id;assert.equal(data.estado,'PENDIENTE_ACTIVACION');assert.equal(data.invitacion,'CAPTURADA_LOCAL');assert.ok(!('token' in data));
  const first=await latest('ACTIVACION');
  assert.equal((await req('administracion','POST',admin,body)).status,409);
  assert.equal((await req('sesion','POST','',{correo,contrasena:p1})).status,401);
  const next=await req(`administracion/${accountId}/invitacion`,'POST',admin,{confirmar:true});assert.equal(next.status,200);assert.equal((await next.json()).invitacion,'CAPTURADA_LOCAL');const second=await latest('ACTIVACION');assert.ok(first!==second);
  assert.equal((await redeem('ACTIVACION',first,p1)).status,400);
  assert.equal((await redeem('ACTIVACION',second,p1,{confirmacion:'distinta'})).status,400);
  assert.equal((await redeem('ACTIVACION',second,p1)).status,200);
  assert.equal((await redeem('ACTIVACION',second,p1)).status,400);
  staffToken=await signIn(correo,p1);assert.equal((await req('administracion','POST',staffToken,body)).status,403);
  const rec=await req('recuperacion','POST','',{correo});assert.equal(rec.status,200);assert.deepEqual(await rec.json(),{solicitudRecibida:true});const reset=await latest('RECUPERACION');
  assert.equal((await redeem('ACTIVACION',reset,p2)).status,400);assert.equal((await redeem('RECUPERACION',reset,p2)).status,200);assert.equal((await redeem('RECUPERACION',reset,p2)).status,400);
  assert.equal((await req('perfil','GET',staffToken)).status,401);staffToken=await signIn(correo,p2);
  assert.equal((await req('sesion','POST','',{correo,contrasena:p1})).status,401);
  const audit=await req('auditoria?accion=ACTIVAR_CUENTA','GET',admin);assert.equal(audit.status,200);assert.ok((await audit.json()).eventos.some(e=>e.idActor===accountId));
 }finally{
  try{
   if(accountId){const r=await req('administracion/'+accountId,'GET',admin);assert.equal(r.status,200);const {cuenta}=await r.json();if(cuenta.estado==='ACTIVA'){const {identificador,estado,roles}=cuenta;const change=await req('administracion/'+accountId,'PATCH',admin,{anterior:{identificador,estado,roles},accion:'ESTADO',estado:'INACTIVA',confirmar:true});assert.equal(change.status,200);}}
  }finally{
   if(staffToken)await req('salir','POST',staffToken).catch(()=>{});await req('salir','POST',admin).catch(()=>{});
   for(const file of messages)await unlink(join(dir,file)).catch(()=>{});
  }
 }
});
