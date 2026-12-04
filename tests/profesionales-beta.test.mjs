import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createRequire} from 'node:module';
import {fileURLToPath} from 'node:url';
import {datosPerfil,filtros,PERFIL,sello,revision,revisionAdmitida,version,respaldoFisico,funcionValida,idValido} from '../backend/src/packages/pk03-administrativa-docente/business/profesionales.model.ts';
import {canOpen} from '../frontend/src/app/workspace/navigation.ts';
import {isBufferedDownload} from '../backend/src/infrastructure/storage/transfer-gate.ts';
import {auditFilters} from '../backend/src/packages/pk01-usuarios-seguridad/business/audit.model.ts';
const require=createRequire(import.meta.url);
require('ts-node').register({project:fileURLToPath(new URL('../backend/tsconfig.json',import.meta.url)),transpileOnly:true});
// Decorated service is exercised with controlled ports; no DB or credentials are used.
const {ProfesionalesService}=require('../backend/src/packages/pk03-administrativa-docente/business/profesionales.service.ts');
const d={nombre:'Ana María Pérez',registro:'00042',cedula:null,correo:'ana@example.invalid',telefono:'+591 (700) 12345',especialidad:'Bases de datos',fecha:'2026-12-01'};
const p={...d,id:'9007199254740993',estado:'VIGENTE'};
const m={id:'10',nombre:d.nombre,registro:d.registro,cedula:d.cedula,correo:d.correo,telefono:d.telefono,estado:'VIGENTE',identidad:true};
const review=(data,rows=[],exclude=null,motivo=null,reutilizar=null)=>({sello:sello(data,rows,exclude),motivo,reutilizar});
const payload=(data=d,r=review(data))=>({datos:data,revision:r,confirmado:true,respaldo:null,funcion:null});
const pdf=Buffer.from('%PDF-1.4\nDocumento ficticio\n%%EOF\n');
function fake(rights,opts={}){const calls=[];const c={};const repo={
 detalle:async(_c,id)=>{calls.push(['detalle',id]);return opts.missing?undefined:opts.profile??p;},
 coincidencias:async()=>{calls.push(['coincidencias']);return opts.matches??[];},
 crear:async(_c,data,link)=>{calls.push(['crear',data,link]);return p.id;},
 modificar:async(_c,id,data)=>{calls.push(['modificar',id,data]);},
 archivar:async(_c,id)=>{calls.push(['archivar',id]);},
 adjuntar:async(_c,id,func,doc)=>{calls.push(['adjuntar',id,func,doc]);if(opts.storageFailure)throw Error('Almacenamiento no disponible');return '42';},
 original:async(_c,id,f)=>{calls.push(['original',id,f]);return opts.original??null;},
 archivos:async()=>{calls.push(['archivos']);return [];},
 listar:async()=>{calls.push(['listar']);return [p];},
 audit:async(_c,...params)=>{calls.push(['audit',...params]);}
 };const access={withPermission:async(_a,required,work)=>{if(!required.every(x=>rights.includes(x)))throw Object.assign(Error('Denegado'),{status:403});return work(c,'7');}};return {service:new ProfesionalesService(access,repo),calls};}
const all=Object.values(PERFIL),status=n=>e=>e.getStatus?.()===n||e.status===n;
test('CU13 datos mínimos, identidad textual, especialidad no registrada y contacto válido',()=>{assert.deepEqual(datosPerfil(d),d);assert.equal(datosPerfil({...d,especialidad:null}).especialidad,null);assert.equal(datosPerfil({...d,correo:' ANA@EXAMPLE.INVALID '}).correo,d.correo);for(const v of [{...d,nombre:'Ana 4'},{...d,correo:'mal'},{...d,telefono:'no es teléfono'},{...d,correo:null,telefono:null},{...d,fecha:'2026-02-30'},{...d,registro:42},{...d,estado:'RECHAZADO'},{...d,nombre:'Ana\u200b Pérez'}])assert.equal(datosPerfil(v),null);assert.ok(idValido(p.id));assert.equal(idValido('9223372036854775808'),false);});
test('CU13 búsqueda: filtros acotados y estado curricular independiente de rechazo',()=>{assert.equal(filtros({}).estado,'VIGENTE');assert.equal(filtros({estado:'ARCHIVADO',especialidad:'Redes',pagina:'2'}).pagina,2);for(const f of [{estado:'RECHAZADO'},{pagina:'0'},{pagina:'501'},{idActor:'1'},{q:['Ana']}])assert.equal(filtros(f),null);});
test('CU13 coincidencias: revisión exacta, justificación y prohibición de duplicar identidad',()=>{assert.ok(revisionAdmitida(d,[],review(d),null));assert.equal(revisionAdmitida(d,[m],review(d,[m],null,'Revisada'),null),false);const contact={...m,registro:null,identidad:false};assert.ok(revisionAdmitida(d,[contact],review(d,[contact],null,'Contacto compartido verificado'),null));assert.equal(revisionAdmitida(d,[contact],review(d,[contact]),null),false);assert.equal(revisionAdmitida(d,[{...contact,nombre:'Otro nombre'}],review(d,[contact],null,'Revisado'),null),false);assert.equal(revisionAdmitida({...d,especialidad:'Otra'},[],review(d),null),false);assert.equal(revision({sello:'x',motivo:null,reutilizar:null}),null);});
test('CU13 identidad previamente registrada sin perfil: reutilización expresa, nunca por nombre',()=>{const prior={...m,estado:null};assert.ok(revisionAdmitida(d,[prior],review(d,[prior],null,'Identidad verificada','10'),null));assert.equal(revisionAdmitida(d,[{...prior,identidad:false}],review(d,[{...prior,identidad:false}],null,'Solo nombre','10'),null),false);assert.equal(revisionAdmitida(d,[prior],review(d,[prior],null,'Sin selección'),null),false);assert.equal(revisionAdmitida(d,[prior],review(d,[prior],p.id,'No fusionar','10'),p.id),false);});
test('CU13 documento físico exige referencia real declarada y categoría explícita',()=>{assert.ok(respaldoFisico({nombre:'CV recibido',referencia:'Expediente ficticio 01',funcion:'CV'}));assert.equal(respaldoFisico({nombre:'CV',referencia:'',funcion:'CV'}),null);assert.equal(funcionValida('PUBLICACION'),false);});
test('CU13 navegación y permisos independientes del cargo; auditoría y límite de descarga',()=>{assert.ok(canOpen('professionalProfiles',{roles:['COORDINADOR'],permisos:[PERFIL.leer]}));assert.equal(canOpen('professionalProfiles',{roles:['DIRECTOR'],permisos:[PERFIL.documentos]}),false);assert.ok(isBufferedDownload('GET','/api/profesionales/1/archivos/2'));assert.ok(isBufferedDownload('HEAD','/API/PROFESIONALES/1/ARCHIVOS/2/'));assert.ok(auditFilters({modulo:'M02',recurso:'PERFIL_PROFESIONAL',accion:'ARCHIVAR_PERFIL'}));});
test('CU13 el servicio deniega archivos y altas sin permisos antes de acceder al repositorio',async()=>{const {service,calls}=fake([PERFIL.leer]);await assert.rejects(service.archivos('a',p.id),status(403));await assert.rejects(service.descargar('a',p.id,'42'),status(403));await assert.rejects(service.crear('a',payload()),status(403));assert.deepEqual(calls,[]);});
test('CU13 alta digital valida firma, confirmación y permiso de documentos; auditoría posterior al vínculo',async()=>{const {service,calls}=fake(all);const b={...payload(),funcion:'CV'};assert.throws(()=>service.crearDigital('a','cv.pdf',encodeURIComponent(JSON.stringify(b)),'true',Buffer.from('archivo no válido')),status(400));assert.equal(calls.length,0);const {service:limited}=fake([PERFIL.leer,PERFIL.crear]);await assert.rejects(limited.crearDigital('a','cv.pdf',encodeURIComponent(JSON.stringify(b)),'true',pdf),status(403));assert.deepEqual(await service.crearDigital('a','cv.pdf',encodeURIComponent(JSON.stringify(b)),'true',pdf),{id:p.id});assert.deepEqual(calls.map(x=>x[0]),['coincidencias','crear','adjuntar','audit']);assert.equal(calls[2][2],'CV');});
test('CU13 revisión desactualizada no escribe, y fallo de almacenamiento no emite auditoría de éxito',async()=>{const stale=fake(all,{matches:[m]});await assert.rejects(stale.service.crear('a',payload()),status(409));assert.deepEqual(stale.calls.map(x=>x[0]),['coincidencias']);const fail=fake(all,{storageFailure:true});await assert.rejects(fail.service.crearDigital('a','cv.pdf',encodeURIComponent(JSON.stringify({...payload(),funcion:'CV'})),'true',pdf),/Almacenamiento/);assert.deepEqual(fail.calls.map(x=>x[0]),['coincidencias','crear','adjuntar']);});
test('CU13 rectificar y archivar requieren versión vigente y conservan auditoría de antes/después',async()=>{const {service,calls}=fake(all);const data={...d,especialidad:'Seguridad'};const b={datos:data,revision:review(data,[],p.id),version:version(p),motivo:'Corrección documentada',confirmado:true};await assert.rejects(service.modificar('a',p.id,{...b,version:'0'.repeat(64)}),status(409));assert.equal(calls.some(x=>x[0]==='modificar'),false);await service.modificar('a',p.id,b);assert.ok(calls.some(x=>x[0]==='modificar'));const audit=calls.find(x=>x[0]==='audit');assert.equal(audit[4].especialidad,d.especialidad);assert.equal(audit[5].especialidad,data.especialidad);await service.archivar('a',p.id,{version:version(p),motivo:'Archivo documentado',confirmado:true});assert.ok(calls.some(x=>x[0]==='archivar'));});
test('CU13 perfiles archivados consultables, pero sin modificación ni nuevas versiones',async()=>{const {service,calls}=fake(all,{profile:{...p,estado:'ARCHIVADO'}});assert.equal((await service.detalle('a',p.id)).perfil.estado,'ARCHIVADO');await assert.rejects(service.adjuntar('a',p.id,'cv.pdf','CV','true',pdf),status(409));await assert.rejects(service.archivar('a',p.id,{version:version(p),motivo:'Prueba',confirmado:true}),status(409));assert.equal(calls.some(x=>x[0]==='adjuntar'||x[0]==='archivar'),false);});
test('CU13 descarga contextual: original ajeno o inexistente no se entrega ni audita como éxito',async()=>{const {service,calls}=fake(all);await assert.rejects(service.descargar('a',p.id,'42'),status(404));assert.deepEqual(calls.map(x=>x[0]),['detalle','original']);const ok=fake(all,{original:{nombre:'cv.pdf',mime:'application/pdf',bytes:pdf}});assert.deepEqual((await ok.service.descargar('a',p.id,'42')).bytes,pdf);assert.equal(ok.calls.at(-1)[2],'DESCARGAR_ARCHIVO');});
test('CU13 migración limitada a aceptación y permisos mínimos, sin alterar tablas ni exponer datos de auditoría',()=>{const sql=readFileSync(new URL('../database/migrations/027_perfiles_profesionales_beta.sql',import.meta.url),'utf8');assert.match(sql,/inet_server_port\(\) IS DISTINCT FROM 5433/);assert.match(sql,/di_pruebas_propietario/);assert.match(sql,/pg_advisory_xact_lock\(20261126,101\)/);assert.doesNotMatch(sql,/\b(?:ALTER TABLE|CREATE TABLE|DROP TABLE|GRANT DELETE|GRANT ALL)\b/i);assert.match(sql,/WHERE r.codigo_rol='DIRECTOR'/);for(const code of all)assert.ok(sql.includes(code));assert.match(sql,/CREATE OR REPLACE VIEW seguridad\.v_auditoria_beta/);assert.doesNotMatch(sql,/datos_anteriores|datos_nuevos|hash_contenido/);});

test('CU13 repositorio: función documental con tipo VARCHAR explícito en inserción y comparación CV',async()=>{
 const {ProfesionalesRepository}=require('../backend/src/packages/pk03-administrativa-docente/data/profesionales.repository.ts');
 const repo=new ProfesionalesRepository();
 for(const funcion of ['CV','CARTA','RESPALDO']){
  const queries=[];const client={query:async(sql,params)=>{queries.push({sql,params});return {rows:[{id:'42'}],rowCount:1};}};
  assert.equal(await repo.adjuntar(client,'7',funcion,{nombre:'Documento ficticio',referencia:'Expediente de prueba'}),'42');
  assert.equal(queries.length,2);
  const link=queries[1];assert.match(link.sql,/SELECT \$1,\$2,\$3::varchar,CASE WHEN \$3::varchar='CV' THEN coalesce\(max\(numero_version_cv\),0\)\+1 ELSE NULL END/);
  assert.deepEqual(link.params,['7','42',funcion]);
 }
});
