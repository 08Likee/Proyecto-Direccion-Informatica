// Por defecto prueba consultas y denegaciones. BETA_SOLICITUD_WRITE=1 deja antecedentes y auditoría ficticios permanentes.
import test from 'node:test';import assert from 'node:assert/strict';import {randomUUID} from 'node:crypto';
const {BETA_DIRECTOR_EMAIL:correo,BETA_DIRECTOR_PASSWORD:contrasena}=process.env;
if(!correo||!contrasena)throw Error('Configurar credenciales del Director de pruebas');
const req=(path,method='GET',token='',body)=>fetch('http://127.0.0.1:3000/api/'+path,{method,headers:{...(token?{Authorization:'Bearer '+token}:{}),...(body?{'Content-Type':'application/json'}:{})},...(body?{body:JSON.stringify(body)}:{}),signal:AbortSignal.timeout(20000)});
test('solicitudes: permisos, categorías, registro, corrección, decisión inmutable',async()=>{
 assert.equal((await req('solicitudes/especial')).status,401);
 const login=await req('cuenta/sesion','POST','',{correo,contrasena});assert.equal(login.status,200);const {token,perfil}=await login.json();
 try{assert.ok(perfil.roles.includes('DIRECTOR'));for(const [kind,tipo] of [['especial','CASO_ESPECIAL'],['tramite','EXENCION']]){
 const path='solicitudes/'+kind;const list=await req(path,'GET',token);assert.equal(list.status,200);assert.ok(Array.isArray((await list.json()).registros));assert.equal((await req(path+'?pagina=0','GET',token)).status,400);assert.equal((await req(path,'POST',token,{})).status,400);
 const catalog=await req(path+'/periodos','GET',token);assert.equal(catalog.status,200);const periods=await catalog.json();assert.ok(Array.isArray(periods));if(process.env.BETA_SOLICITUD_WRITE!=='1')continue;
 assert.ok(periods.length,'Se requiere periodo académico verificado para pruebas de escritura');const fecha=new Intl.DateTimeFormat('en-CA',{timeZone:'America/La_Paz',year:'numeric',month:'2-digit',day:'2-digit'}).format(new Date());
 const datos={tipo,registro:'TEST-'+randomUUID(),nombre:'Estudiante Prueba',fecha,modalidad:'PRESENCIAL',periodo:periods[0].id};const b={datos,respaldo:{nombre:'Documento ficticio para integración',referencia:'PRUEBA AUTOMATIZADA SIN VALIDEZ INSTITUCIONAL'},confirmado:true};const create=await req(path,'POST',token,b);assert.equal(create.status,201);const {id}=await create.json();assert.equal((await req(path,'POST',token,b)).status,409);
 const cambio={...datos,modalidad:'VIRTUAL'};assert.equal((await req(path+'/'+id,'PATCH',token,{anterior:datos,datos:cambio,motivo:'Prueba de rectificación',confirmado:true})).status,200);const docs=await req(path+'/'+id+'/respaldos','GET',token);assert.equal(docs.status,200);const [doc]=await docs.json();assert.ok(doc.id);const v={anterior:cambio,resultado:'RECHAZADO',fundamento:'Prueba automatizada sin validez institucional',respaldo:doc.id,revisado:true,confirmado:true};assert.equal((await req(path+'/'+id+'/decision','POST',token,{...v,revisado:false})).status,400);assert.equal((await req(path+'/'+id+'/decision','POST',token,v)).status,201);assert.equal((await req(path+'/'+id+'/decision','POST',token,v)).status,409);const detail=await req(path+'/'+id,'GET',token);assert.equal((await detail.json()).estado,'RECHAZADO');
 }}finally{await req('cuenta/salir','POST',token)}
});
