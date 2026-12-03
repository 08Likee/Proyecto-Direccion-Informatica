// Only the isolated beta. BETA_FILES_WRITE=1 creates permanent fictional records and files.
import test from 'node:test';import assert from 'node:assert/strict';import {randomUUID} from 'node:crypto';
const {BETA_DIRECTOR_EMAIL:correo,BETA_DIRECTOR_PASSWORD:contrasena}=process.env;
if(!correo||!contrasena)throw Error('Configurar credenciales del Director de pruebas');
const base='http://127.0.0.1:3000/api/';
const req=(path,method='GET',token='',body)=>fetch(base+path,{method,headers:{...(token?{Authorization:'Bearer '+token}:{}),...(body?{'Content-Type':'application/json'}:{})},...(body?{body:JSON.stringify(body)}:{}),signal:AbortSignal.timeout(20000)});
const upload=(path,token,bytes,datos,confirmed=true,name='Prueba.pdf')=>fetch(base+'archivos/'+path,{method:'POST',headers:{...(token?{Authorization:'Bearer '+token}:{}),'Content-Type':'application/octet-stream','x-beta-nombre':encodeURIComponent(name),'x-beta-confirmado':String(confirmed),...(datos?{'x-beta-datos':encodeURIComponent(JSON.stringify(datos))}:{})},body:bytes,signal:AbortSignal.timeout(180000)});
function fixturePdf(){let s='%PDF-1.4\n';const offsets=[0];const objects=['<< /Type /Catalog /Pages 2 0 R >>','<< /Type /Pages /Kids [3 0 R] /Count 1 >>','<< /Type /Page /Parent 2 0 R /MediaBox [0 0 100 100] /Contents 4 0 R >>','<< /Length 0 >>\nstream\n\nendstream'];objects.forEach((x,i)=>{offsets.push(Buffer.byteLength(s));s+=`${i+1} 0 obj\n${x}\nendobj\n`});const start=Buffer.byteLength(s);s+=`xref\n0 5\n0000000000 65535 f \n${offsets.slice(1).map(n=>String(n).padStart(10,'0')+' 00000 n \n').join('')}trailer\n<< /Size 5 /Root 1 0 R >>\nstartxref\n${start}\n%%EOF\n`;return Buffer.from(s);}
const pdf=fixturePdf();
test('archivos: denegación anónima, vinculación, integridad y límites de expediente',async()=>{
 assert.equal((await req('archivos/correspondencia/1')).status,401);
 assert.equal((await req('archivos/correspondencia/1/1')).status,401);
 assert.equal((await upload('correspondencia/1','',pdf)).status,401);
 const login=await req('cuenta/sesion','POST','',{correo,contrasena});assert.equal(login.status,200);const {token,perfil}=await login.json();
 try{assert.ok(perfil.roles.includes('DIRECTOR'));assert.ok(perfil.permisos.includes('CU05_DOCUMENTOS_CORRESPONDENCIA_BETA'));assert.equal((await req('archivos/correspondencia/0','GET',token)).status,400);if(process.env.BETA_FILES_WRITE!=='1')return;
 const fecha=new Intl.DateTimeFormat('en-CA',{timeZone:'America/La_Paz',year:'numeric',month:'2-digit',day:'2-digit'}).format(new Date());
 const v={sentido:'ENTRANTE',tipo:'OFICIO',referencia:'TEST-'+randomUUID(),asunto:'PRUEBA ARCHIVOS SIN VALIDEZ',fecha,remitente:'Prueba origen',destinatario:'Prueba destino',modalidad:null,requiereRespuesta:false,confirmado:true,coincidencias:[]};
 const initial={...v,referencia:v.referencia+'-ALTA'};
 assert.equal((await upload('correspondencia/nueva',token,Buffer.from('No es PDF'),initial)).status,400);
 const before=await req('correspondencia?sentido=ENTRANTE&tipo=OFICIO&desde='+fecha+'&hasta='+fecha,'GET',token);assert.equal(before.status,200);assert.ok(!(await before.json()).registros.some(x=>x.referencia===initial.referencia));
 const initialUpload=await upload('correspondencia/nueva',token,pdf,initial);assert.equal(initialUpload.status,201);const initialId=(await initialUpload.json()).id;
 const initialList=await req('archivos/correspondencia/'+initialId,'GET',token);assert.equal(initialList.status,200);const initialFiles=(await initialList.json()).archivos;assert.equal(initialFiles.length,1);
 const initialDownload=await req('archivos/correspondencia/'+initialId+'/'+initialFiles[0].id,'GET',token);assert.equal(initialDownload.status,200);assert.deepEqual(Buffer.from(await initialDownload.arrayBuffer()),pdf);
 const create=await req('correspondencia','POST',token,v);assert.equal(create.status,201);const {id}=await create.json();const path='correspondencia/'+id;
 assert.equal((await upload(path,token,pdf,undefined,false)).status,400);assert.equal((await upload(path,token,Buffer.from('No es un PDF'))).status,400);assert.equal((await upload(path,token,pdf,undefined,true,'../Prueba.pdf')).status,400);
 const attached=await upload(path,token,pdf);assert.equal(attached.status,201);const archivo=(await attached.json()).id;
 const list=await req('archivos/'+path,'GET',token);assert.equal(list.status,200);const found=(await list.json()).archivos.find(x=>x.id===archivo);assert.ok(found?.descargable);assert.equal(found.ubicacion,undefined);assert.equal(found.hash,undefined);
 const download=await req('archivos/'+path+'/'+archivo,'GET',token);assert.equal(download.status,200);assert.match(download.headers.get('content-disposition'),/^attachment/);assert.equal(download.headers.get('cache-control'),'no-store');assert.deepEqual(Buffer.from(await download.arrayBuffer()),pdf);assert.equal((await req('archivos/'+path+'/'+archivo)).status,401);
 // Opt-in adicional: conserva un archivo ficticio de 50 MB en el almacenamiento de prueba.
 if(process.env.BETA_FILES_LIMIT==='1'){
  const max=50_000_000;const bytes=Buffer.alloc(max+1,32);pdf.copy(bytes);Buffer.from('%%EOF\n').copy(bytes,max-6);
  assert.equal((await upload(path,token,bytes)).status,413);
  const atLimit=await upload(path,token,bytes.subarray(0,max));assert.equal(atLimit.status,201);
  const largeId=(await atLimit.json()).id;const large=await fetch(base+'archivos/'+path+'/'+largeId,{headers:{Authorization:'Bearer '+token},signal:AbortSignal.timeout(180000)});assert.equal(large.status,200);assert.deepEqual(Buffer.from(await large.arrayBuffer()),bytes.subarray(0,max));
 }
 const other=await req('correspondencia','POST',token,{...v,referencia:v.referencia+'-2'});assert.equal(other.status,201);const otherId=(await other.json()).id;const target='archivos/correspondencia/'+otherId;assert.equal((await req(target+'/'+archivo,'GET',token)).status,404);
 const reuse={origen:id,archivo,motivo:'Prueba automatizada sin validez institucional',confirmado:true};
 assert.equal((await req(target+'/reutilizar','POST','',reuse)).status,401);assert.equal((await req(target+'/reutilizar','POST',token,{...reuse,confirmado:false})).status,400);
 assert.equal((await req('archivos/especial/'+otherId+'/reutilizar','POST',token,reuse)).status,404);
 const reused=await req(target+'/reutilizar','POST',token,reuse);assert.equal(reused.status,201);assert.equal((await reused.json()).id,archivo);
 assert.equal((await req(target+'/reutilizar','POST',token,reuse)).status,409);
 const duplicate=await req(target+'/'+archivo,'GET',token);assert.equal(duplicate.status,200);assert.deepEqual(Buffer.from(await duplicate.arrayBuffer()),pdf);
 const original=await req('archivos/'+path+'/'+archivo,'GET',token);assert.equal(original.status,200);assert.deepEqual(Buffer.from(await original.arrayBuffer()),pdf);
 const audit=await req('cuenta/auditoria?modulo=M02&accion=REUTILIZAR_ARCHIVO','GET',token);assert.equal(audit.status,200);const log=await audit.json();assert.ok(log.modulos.includes('M02'));assert.ok(log.eventos.length>0);assert.ok(log.eventos.every(e=>e.modulo==='M02'&&e.accion==='REUTILIZAR_ARCHIVO'&&!Object.hasOwn(e,'datos_nuevos')));
 const periods=await req('solicitudes/especial/periodos','GET',token);assert.equal(periods.status,200);const p=await periods.json();assert.ok(p.length,'Se requiere un periodo real para probar alta digital');
 const datos={tipo:'CASO_ESPECIAL',registro:'TEST-'+randomUUID(),nombre:'Estudiante Prueba',fecha,modalidad:'PRESENCIAL',periodo:p[0].id};
 const digital=await upload('especial/nueva',token,pdf,datos);assert.equal(digital.status,201);const sid=(await digital.json()).id;const docs=await req('solicitudes/especial/'+sid+'/respaldos','GET',token);assert.equal(docs.status,200);const [doc]=await docs.json();assert.equal(doc.soporte,'DIGITAL');assert.equal((await req('archivos/especial/'+sid+'/'+doc.id,'GET',token)).status,200);assert.equal((await req('archivos/tramite/'+sid+'/'+doc.id,'GET',token)).status,404);
 const decision={anterior:datos,resultado:'RECHAZADO',fundamento:'Prueba automatizada sin validez institucional',respaldo:doc.id,revisado:true,confirmado:true};assert.equal((await req('solicitudes/especial/'+sid+'/decision','POST',token,decision)).status,201);assert.equal((await upload('especial/'+sid,token,pdf)).status,409);
 }finally{await req('cuenta/salir','POST',token)}
});
