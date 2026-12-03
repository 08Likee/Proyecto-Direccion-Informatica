import test from 'node:test';
import assert from 'node:assert/strict';
import {mkdtemp,writeFile,rm} from 'node:fs/promises';
import {readFileSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {capturedToken,readCapture,findNotice,waitNotice,assertFixtureProfile,checkSolicitud,checkPublication,checkInvitation} from '../scripts/flujos-aceptacion-beta.mjs';
import {invitationError,invitationOutcome} from '../frontend/src/packages/pk01-usuarios-seguridad/invitation-feedback.ts';
const token='a'.repeat(43),correo='b29-fixture@example.invalid';
const message=(t=token,c=correo,kind='ACTIVACION',host='http://127.0.0.1:5173')=>`BUZON LOCAL DE PRUEBAS — NO ENVIADO POR CORREO\nPara: ${c}\nTipo: ${kind}\nEnlace individual: ${host}/#flujo=${kind}&token=${t}\nElimine este mensaje después de usarlo.\n`;
test('flujos: enlace local exacto, sin aceptar destinatarios, tipos o servidores distintos',()=>{
 assert.equal(capturedToken(message(),correo,'ACTIVACION'),token);
 for(const wrong of [message(token,'other@example.invalid'),message(token,correo,'RECUPERACION'),message(token,correo,'ACTIVACION','https://example.org'),message('abc'),message().replace('&token=','&extra=1&token=')])assert.equal(capturedToken(wrong,correo,'ACTIVACION'),null);
});
test('flujos: buzón exige una coincidencia nueva y no consume archivos de otros titulares',async()=>{
 const dir=await mkdtemp(join(tmpdir(),'beta29-mail-'));try{
 const a='123-00000000-0000-4000-8000-000000000001.txt',b='124-00000000-0000-4000-8000-000000000002.txt';
 await writeFile(join(dir,a),message());await writeFile(join(dir,b),message(token,'other@example.invalid'));
 const seen=new Set();assert.equal(await readCapture(dir,correo,'ACTIVACION',seen),token);assert.deepEqual([...seen],[a]);await assert.rejects(readCapture(dir,correo,'ACTIVACION',seen),{code:'BUZON_NO_UNIVOCO'});
 await writeFile(join(dir,b),message('b'.repeat(43)));assert.equal(await readCapture(dir,correo,'ACTIVACION',seen),'b'.repeat(43));
 }finally{await rm(dir,{recursive:true,force:true});}
});
test('flujos: avisos se identifican por categoría, recurso y operación, con paginación',async()=>{
 const calls=[];const call=async(path,method,t)=>{calls.push(path);assert.equal(t,'destinatario');return path.endsWith('=1')?{registros:[{id:'8',categoria:'tramite',recurso:'9',tipo:'REGISTRAR_SOLICITUD'}],haySiguiente:true}:{registros:[{id:'10',categoria:'especial',recurso:'9',tipo:'REGISTRAR_SOLICITUD',lectura:null}],haySiguiente:false};};
 assert.equal((await findNotice(call,'destinatario','especial','9','REGISTRAR_SOLICITUD','nuevos')).id,'10');assert.equal(calls.length,2);assert.ok(calls.every(x=>x.includes('filtro=nuevos')));
 assert.equal(await findNotice(call,'destinatario','especial','9','RESOLVER_SOLICITUD'),null);
});
test('flujos: espera de avisos acotada y no declara éxito si el trabajador no genera el evento',async()=>{
 let now=0,calls=0;const call=async()=>{calls++;return {registros:[],haySiguiente:false};};await assert.rejects(waitNotice(call,'t','especial','9','REGISTRAR_SOLICITUD',{timeout:6000,clock:()=>now,pause:async ms=>{now+=ms;}}),{code:'AVISO_NO_GENERADO'});assert.equal(now,6000);assert.ok(calls<=3);
});
test('flujos: exige perfil exacto, permisos y titularidad antes de escrituras',()=>{
 const p={id:'10',correo,roles:['COORDINADOR'],permisos:['X']};assert.doesNotThrow(()=>assertFixtureProfile(p,correo,['X']));for(const bad of [{...p,correo:'other@example.invalid'},{...p,id:'0'},{...p,permisos:[]},{...p,roles:['DIRECTOR']}])assert.throws(()=>assertFixtureProfile(bad,correo,['X']),{code:'PERFIL_O_PERMISOS'});
});
test('flujos: contrato de solicitudes exige confirmación, autorización, aviso propio y resolución inmutable (API simulada)',async()=>{
 for(const [kind,tipo,resultado] of [['especial','CASO_ESPECIAL','ACEPTADO'],['tramite','EXENCION','ACEPTADO'],['tramite','CAMBIO_CARRERA','RECHAZADO']]){
  const calls=[],records=[];let datos,estado='PENDIENTE';const path=`solicitudes/${kind}`;
  const call=async(p,m,t,b,e=200)=>{calls.push({p,m,t,b:structuredClone(b),e});if(e>=400)return;
   if(p===path&&m==='POST'){assert.equal(t,'registrador');datos=b.datos;return {id:'101',estado};}
   if(p.startsWith(path+'?'))return {registros:[{id:'101'}]};
   if(p===path+'/101'&&m==='GET')return {...datos,id:'101',estado,decisor:estado==='PENDIENTE'?null:'11'};
   if(p===path+'/101/respaldos')return [{id:'102',soporte:'FISICO'}];
   if(p===path+'/101/decision'){assert.equal(t,'director');estado=b.resultado;return {id:'101',estado};}
   if(p.startsWith('servicios/avisos?'))return {registros:[{id:t==='director'?'201':'202',categoria:kind,recurso:'101',tipo:t==='director'?'REGISTRAR_SOLICITUD':'RESOLVER_SOLICITUD',lectura:p.includes('filtro=leidos')?'now':null}],haySiguiente:false};
   if(p.startsWith('servicios/avisos/'))return {id:p.split('/').at(-1),leido:true};throw Error('ruta inesperada');};
  await checkSolicitud({call,registrar:'registrador',director:'director',directorId:'11',outsider:'ajeno',period:'36',run:'fixture',kind,tipo,resultado,record:async(k,d)=>records.push({k,d})});
  assert.equal(estado,resultado);assert.ok(calls.some(x=>x.p===path+'/101/decision'&&x.t==='registrador'&&x.e===403));assert.ok(calls.some(x=>x.p===path+'/101/decision'&&x.e===409));assert.equal(calls.filter(x=>x.p.startsWith('servicios/avisos/')&&x.e===404).length,2);assert.ok(records.some(x=>x.k==='avisos'));
  if(kind==='tramite'&&resultado==='ACEPTADO'){assert.ok(calls.some(x=>x.e===400&&x.b?.revisado===true&&!x.b.referenciaRequisitos));assert.match(calls.find(x=>x.p.endsWith('/decision')&&x.e===201).b.referenciaRequisitos,/FICTICIA/);}
 }
});
test('flujos: publicación con PNG compara bytes y deniega borrador y retiro (API simulada)',async()=>{
 let bytes,name,publicada=false;const history=[];const call=async(p,m='GET',t,b,e=200)=>{history.push({p,m,t,e});if(e>=400)return;if(p==='servicios/publicaciones')return {id:'1'};if(p.endsWith('/publicar')){assert.equal(t,'director');publicada=true;return {id:'1'};}if(p.endsWith('/retirar')){publicada=false;return {id:'1'};}if(p==='publicaciones/1'){assert.ok(publicada);return {adjuntos:[{id:'2',nombre:name,mime:'image/png',tamano:String(bytes.length)}]};}if(p==='publicaciones?tipo=COMUNICADO')return [{id:'1',portada:{id:'2'}}];throw Error('ruta inesperada');};
 const binary=async(p,m,t,e,upload)=>{history.push({p,m,t,e});if(e===404)return;if(m==='POST'){bytes=upload.bytes;name=decodeURIComponent(upload.headers['x-beta-nombre']);return {archivo:'2'};}assert.ok(t==='preparador'||publicada);return bytes;};
 await checkPublication({call,binary,director:'director',preparer:'preparador',run:'fixture',record:async()=>{}});assert.equal(publicada,false);assert.equal(history.filter(x=>x.e===404).length,4);assert.ok(history.some(x=>x.e===403&&x.p.endsWith('/publicar')));
});
test('alta: feedback bilingüe distingue captura, aceptación del proveedor, fallo e incertidumbre',()=>{
 for(const l of ['es','en']){for(const kind of ['CAPTURADA_LOCAL','ACEPTADA_PROVEEDOR','FALLIDA','INCIERTA']){const result=invitationOutcome(l,kind);assert.equal(result.warning,['FALLIDA','INCIERTA'].includes(kind));assert.ok(result.message);assert.notEqual(invitationOutcome(l,kind,true).message,result.message);}assert.equal(invitationOutcome(l,'UNKNOWN'),null);assert.notEqual(invitationError(l,400),invitationError(l,409));assert.equal(invitationError(l,503),invitationError(l));}
 assert.match(invitationError('es',503),/antes de repetir/);assert.match(invitationOutcome('es','CAPTURADA_LOCAL').message,/no se envió correo real/);assert.match(invitationOutcome('es','ACEPTADA_PROVEEDOR').message,/todavía no confirmada/);
});
test('flujos: lanzador de escritura requiere confirmación, destino validado y API temporal (estático)',()=>{
 const read=p=>readFileSync(new URL('../'+p,import.meta.url),'utf8');const ps=read('scripts/entorno-aceptacion-beta.ps1'),js=read('scripts/entorno-aceptacion-beta.mjs'),flows=read('scripts/flujos-aceptacion-beta.mjs');
 assert.match(ps,/Read-Host 'Escriba PROBAR-5433 para confirmar'/);assert.match(ps,/Contrasena del Director de aceptacion' -AsSecureString/);assert.match(js,/BETA_FLOW_CONFIRM!=='PROBAR-5433'/);assert.match(js,/bootstrap\(0,true\)/);assert.ok(js.indexOf('await verifyIdentity(security')<js.indexOf('await runFlows('));assert.match(flows,/open\(journal,'wx'/);assert.doesNotMatch(flows,/DELETE FROM|UPDATE seguridad|console\.log\(.*contrasena/);
});
test('flujos: alta, reemisión, activación, revocación y limpieza selectiva del buzón (API simulada)',async()=>{
 const dir=await mkdtemp(join(tmpdir(),'beta29-inv-')),first='a'.repeat(43),second='b'.repeat(43),own='b29-fixture@example.invalid';
 const filename=i=>`${i}-00000000-0000-4000-8000-000000000001.txt`,records=[],calls=[];let inactive=false;
 try{
  await writeFile(join(dir,filename(100)),message(token,'otro@example.invalid'));
  const call=async(p,m,t,b,e=200)=>{calls.push({p,m,t,e});if(e>=400){if(p==='cuenta/credencial-inicial')assert.ok(b.token===first||b.token===second);return;}
   if(p==='cuenta/administracion'){assert.equal(b.correo,own);await writeFile(join(dir,filename(101)),message(first,own));return {id:'10',estado:'PENDIENTE_ACTIVACION',invitacion:'CAPTURADA_LOCAL'};}
   if(p.endsWith('/invitacion')){await writeFile(join(dir,filename(102)),message(second,own));return {invitacion:'CAPTURADA_LOCAL'};}
   if(p==='cuenta/credencial-inicial'){assert.equal(b.token,second);assert.equal(b.contrasena,b.confirmacion);return {actualizada:true};}
   if(p==='cuenta/administracion/10'&&m==='GET')return {cuenta:{estado:'ACTIVA',identificador:'B29-P-fixture',roles:['PERSONAL_APOYO']}};
   if(p==='cuenta/administracion/10'&&m==='PATCH'){assert.deepEqual(b.anterior,{estado:'ACTIVA',identificador:'B29-P-fixture',roles:['PERSONAL_APOYO']});assert.equal(b.estado,'INACTIVA');inactive=true;return {actualizada:true};}throw Error('ruta inesperada');};
  let loggedOut=false;await checkInvitation({call,director:'director',outsider:'ajeno',run:'fixture',record:async(k,d)=>records.push({k,d}),mailbox:dir,login:async c=>({token:'nuevo',perfil:{id:'10',correo:c.correo,roles:['PERSONAL_APOYO'],permisos:[]}}),logout:async(t,revoked)=>{assert.equal(t,'nuevo');assert.equal(revoked,true);loggedOut=true;}});
  assert.ok(inactive&&loggedOut);assert.ok(records.some(x=>x.k==='cuenta_inactiva'));assert.ok(calls.some(x=>x.p==='cuenta/perfil'&&x.e===401));assert.equal(await readFileSync(join(dir,filename(100)),'utf8'),message(token,'otro@example.invalid'));for(const i of [101,102])assert.throws(()=>readFileSync(join(dir,filename(i))),{code:'ENOENT'});
 }finally{await rm(dir,{recursive:true,force:true});}
});
