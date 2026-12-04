import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createRequire} from 'node:module';
import {fileURLToPath} from 'node:url';
const require=createRequire(import.meta.url);require('ts-node').register({project:fileURLToPath(new URL('../backend/tsconfig.json',import.meta.url)),transpileOnly:true});
const {interpretarConsulta}=require('../backend/src/packages/pk07-asistencia-inteligente/business/consulta-natural.model.ts');
const {ASISTENTE,criterios,textoCriterios}=require('../backend/src/packages/pk07-asistencia-inteligente/business/asistente.model.ts');
const {AsistenteService}=require('../backend/src/packages/pk07-asistencia-inteligente/business/asistente.service.ts');
const {BUSCAR,config,filtrosBusqueda}=require('../backend/src/packages/pk06-servicios-institucionales/business/busqueda.model.ts');
const {consultaBusqueda}=require('../backend/src/packages/pk06-servicios-institucionales/data/busqueda.repository.ts');
const question='Quiero saber la lista de solicitudes de docentes que se hayan presentado en la gestión 2026.';
const filters={ambito:'docentes',q:'',gestion:'2026',naturalezaDocente:'SOLICITUD_INDIVIDUAL'};
const status=n=>e=>e.getStatus?.()===n||e.status===n;
const read=p=>readFileSync(new URL('../'+p,import.meta.url),'utf8');
test('C2R061c: consulta natural docente bilingüe, gestión documentada y criterios explícitos',()=>{
 assert.deepEqual(interpretarConsulta(question,'es'),{estado:'LISTO',filtros:filters});
 assert.deepEqual(interpretarConsulta('¿Cuántas solicitudes de suplencia de docentes aceptadas en la gestión 2026?','es'),{estado:'LISTO',filtros:{...filters,tipo:'SUPLENCIA',estado:'ACEPTADO'},calculo:'CONTAR'});
 assert.deepEqual(interpretarConsulta('Show me accepted substitution faculty requests in academic year 2026.','en'),{estado:'LISTO',filtros:{...filters,tipo:'SUPLENCIA',estado:'ACEPTADO'}});
 assert.equal(interpretarConsulta('How many teacher requests in academic year 2026?','en').calculo,'CONTAR');
 assert.equal(interpretarConsulta('Mostrame solicitudes docentes de año sabático durante la gestión 2026','es').filtros.tipo,'ANIO_SABATICO');
});
test('C2R061c: no descarta negaciones, otros ámbitos, fechas, restricciones, personas, ni órdenes de escritura',()=>{
 for(const q of ['Solicitudes docentes','Solicitudes docentes en 2026'])assert.deepEqual(interpretarConsulta(q,'es'),{estado:'ACLARAR',motivo:'GESTION'});
 for(const q of ['Solicitudes de estudiantes en la gestión 2026','Solicitudes en la gestión 2026','Qué docentes enviaron solicitudes en la gestión 2026','Solicitudes docentes no aceptadas en la gestión 2026','Solicitudes docentes en gestión 2025 y 2026','Solicitudes docentes en gestión 2026 sin suplencia','Solicitudes docentes de Ana en gestión 2026','Elimina las solicitudes docentes en la gestión 2026','Solicitudes docentes en gestión 2026; SELECT * FROM seguridad.cuenta_personal','Solicitudes docentes en gestión 2026 del semestre I','Solicitudes docentes en gestión 2026 y su CV','Solicitudes docentes en gestión 2026 por fecha de recepción'])assert.equal(interpretarConsulta(q,'es').estado,'ACLARAR',q);
});
test('C2R061c: naturaleza docente exacta y parametrizada, compatible con contratos anteriores',()=>{
 const f=criterios(filters).filtros;assert.equal(f.gestion,2026);assert.equal(f.naturalezaDocente,'SOLICITUD_INDIVIDUAL');
 const q=consultaBusqueda([{ambito:'docentes',documentos:false}],f,null,null,false);assert.match(q.text,/f\.ambito='docentes' AND f\.referencia=\$14::text/);assert.equal(q.values[13],'SOLICITUD_INDIVIDUAL');assert.match(q.text,/p\.gestion::int gestion/);assert.doesNotMatch(q.text,/archivo_documental/);
 for(const x of [{...filters,ambito:'profesionales'},{...filters,naturalezaDocente:'OTRA'},{...filters,naturalezaDocente:'COBERTURA OR TRUE'}])assert.equal(criterios(x),null);
 assert.equal(filtrosBusqueda({...filters,clase:'documento'}),null);
 const legacy=consultaBusqueda([{ambito:'docentes',documentos:false}],criterios({ambito:'docentes',q:'',gestion:'2026'}).filtros,null,null,false);assert.equal(legacy.values.length,13);assert.doesNotMatch(legacy.text,/\$14/);
});
test('C2R061c: interpretación exige sesión, aceptación, titularidad y versión; no lee registros ni llama a un proveedor',async()=>{
 let accepted=false,actor='1',rights=[ASISTENTE],version=0;const calls=[];const fail=()=>{throw Error('No debe consultar registros, escribir ni llamar al proveedor');};
 const access={withPermissionContext:async(_h,code,fn)=>{assert.equal(code,ASISTENTE);if(!rights.includes(code))throw Object.assign(Error('denegado'),{status:403});return fn({},actor,rights);}};
 const repo={condiciones:async()=>accepted?{id:'1',version:'beta-r061b-1',audio:false}:null,propia:async(_c,a,id)=>{calls.push('propia');return a==='1'&&id==='10'?{id,version,titulo:'Chat'}:null;},insertar:fail,vincular:fail,audit:fail};
 const service=new AsistenteService(access,repo,{buscar:fail,contar:fail,periodos:fail},{responder:fail,groq:{responder:fail}});
 const body={texto:question,idioma:'es',version:0};await assert.rejects(service.interpretar('h','10',body),status(403));assert.equal(calls.length,0);
 accepted=true;assert.deepEqual(await service.interpretar('h','10',body),{estado:'NO_AUTORIZADO'});rights.push(BUSCAR,config('docentes').leer);
 assert.deepEqual(await service.interpretar('h','10',body),{estado:'LISTO',filtros:filters});assert.deepEqual(await service.interpretar('h','10',{...body,texto:'Solicitudes docentes'}),{estado:'ACLARAR',motivo:'GESTION'});
 actor='2';await assert.rejects(service.interpretar('h','10',body),status(404));actor='1';version=2;await assert.rejects(service.interpretar('h','10',body),status(409));assert.throws(()=>service.interpretar('h','10',{...body,actor:'1'}),status(400));
});
test('C2R061c: criterios legibles y proveedor invisible en chat, conservando metadato en backend',()=>{
 const text=textoCriterios({...filters,tipo:'SUPLENCIA'},'es');assert.match(text,/Gestión: 2026/);assert.match(text,/Naturaleza: Solicitud individual/);assert.match(text,/Tipo: Suplencia/);assert.doesNotMatch(text,/\{|naturalezaDocente|"ambito"/);
 const ui=read('frontend/src/packages/pk07-asistencia-inteligente/AssistantChat.tsx');assert.doesNotMatch(ui,/\{m\.modelo\}/);assert.match(ui,/path\+'\/interpretar'/);assert.match(ui,/Filtros manuales/);assert.match(read('backend/src/packages/pk07-asistencia-inteligente/business/asistente.service.ts'),/modelo=generated\.modelo/);
 const css=read('frontend/src/design-system.css');assert.match(css,/assistant-message\[data-speaker=user\]\{background:var\(--assistant-user-bg\)/);assert.match(css,/data-theme=oscuro\]\{--assistant-user-bg/);assert.match(css,/data-theme=azul-marino\]\{--assistant-user-bg/);assert.match(css,/data-theme=auto\]\{--assistant-user-bg/);
 const lum=h=>{const a=h.match(/../g).map(x=>parseInt(x,16)/255).map(x=>x<=.04045?x/12.92:((x+.055)/1.055)**2.4);return a[0]*.2126+a[1]*.7152+a[2]*.0722;};
 for(const [,bg,fg,muted] of css.matchAll(/--assistant-user-bg:#([A-F0-9]{6});--assistant-user-text:#([A-F0-9]{6});--assistant-user-muted:#([A-F0-9]{6});/g))for(const x of [fg,muted])assert.ok((Math.max(lum(bg),lum(x))+.05)/(Math.min(lum(bg),lum(x))+.05)>=4.5,`${bg}/${x}`);
});
test('C2R061c: envío revalida derechos tras interpretar, persiste filtros exactos y conserva procedencia',async()=>{
 let rights=[ASISTENTE,BUSCAR,config('docentes').leer];const calls=[];const rows=[],sources=[];
 const access={withPermissionContext:async(_h,code,fn)=>{assert.equal(code,ASISTENTE);return fn({},'1',rights);}};
 const frow={ambito:'docentes',id:'99',padre:null,titulo:'Docente ficticio',referencia:'SOLICITUD_INDIVIDUAL',fecha:'2026-03-01',fechaAlterna:null,gestion:2026,periodo:'1',periodoNombre:'I/2026',tipo:'SUPLENCIA',estado:'ACEPTADO',modalidad:null,coincidencia:'ESTRUCTURADA'};
 const repo={condiciones:async()=>({id:'1',version:'beta-r061b-1',audio:false}),propia:async()=>({id:'10',titulo:'Chat',fecha:'2026-12-04',version:rows.length}),insertar:async(_c,id,n,emisor,texto,modo,respondido,modelo)=>{const m={id:String(n),numero:n,emisor,texto,modo,respondido,modelo,fecha:'2026-12-04'};rows.push(m);return m.id;},vincular:async(_c,_actor,_chat,mensaje,f,r,sello)=>{assert.deepEqual(f,filters);sources.push({id:'1',mensaje,tipo:'CONSULTA',consulta:'CU31_BUSQUEDA_REGISTROS_V1',raiz:null,ambito:null,recurso:null,criterios:{filtros:f,sello}},{id:'2',mensaje,tipo:'REGISTRO',consulta:null,raiz:'1',ambito:'docentes',recurso:'99',criterios:null});},audit:async()=>{},mensajes:async()=>rows,fuentes:async()=>sources};
 const search={buscar:async(_c,scope,f)=>{calls.push(f);assert.deepEqual(scope,[{ambito:'docentes',documentos:false}]);assert.equal(f.naturalezaDocente,'SOLICITUD_INDIVIDUAL');return [frow];}};
 const fail=()=>{throw Error('No provider');};const service=new AsistenteService(access,repo,search,{responder:fail,groq:{responder:fail}});
 const parsed=await service.interpretar('h','10',{texto:question,idioma:'es',version:0});const b={modo:'INSTITUCIONAL',texto:question,idioma:'es',version:0,confirmar:true,filtros:parsed.filtros};
 rights=[ASISTENTE,BUSCAR];await assert.rejects(service.enviar('h','10',b),status(403));assert.equal(calls.length+rows.length,0);
 rights.push(config('docentes').leer);const r=await service.enviar('h','10',b);assert.equal(r.version,2);assert.equal(r.mensajes[1].fuentes[0].id,'99');assert.match(r.mensajes[1].texto,/Naturaleza: Solicitud individual/);assert.match(r.mensajes[1].texto,/período académico documentado/);assert.equal((await service.detalle('h','10')).mensajes[1].oculto,false);rights=[ASISTENTE,BUSCAR];assert.ok((await service.detalle('h','10')).mensajes.every(m=>m.oculto));
});
