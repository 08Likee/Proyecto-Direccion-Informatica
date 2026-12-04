import test from 'node:test';
import assert from 'node:assert/strict';
import {createRequire} from 'node:module';
import {fileURLToPath} from 'node:url';
const require=createRequire(import.meta.url);require('ts-node').register({project:fileURLToPath(new URL('../backend/tsconfig.json',import.meta.url)),transpileOnly:true});
const {interpretarConsulta}=require('../backend/src/packages/pk07-asistencia-inteligente/business/consulta-natural.model.ts');
const {ASISTENTE,criterios,turno,textoInstitucional}=require('../backend/src/packages/pk07-asistencia-inteligente/business/asistente.model.ts');
const {AsistenteService}=require('../backend/src/packages/pk07-asistencia-inteligente/business/asistente.service.ts');
const {BUSCAR,config}=require('../backend/src/packages/pk06-servicios-institucionales/business/busqueda.model.ts');
const {consultaBusqueda,BusquedaRepository}=require('../backend/src/packages/pk06-servicios-institucionales/data/busqueda.repository.ts');
const f={ambito:'docentes',q:'',naturalezaDocente:'SOLICITUD_INDIVIDUAL',gestion:'2026'};
test('C2R063: reproduce captura real y variantes de audio, tipos y estados sin formularios',()=>{
 for(const q of ['muestrame las solicitudes de docentes que se hicieron en la gestión 2026.','Por favor, mostrame las solicitudes docentes de la gestión 2026.','Quisiera saber las solicitudes de docente que se han presentado durante la gestión 2026','Necesito ver las solicitudes docentes gestión 2026']){
  // The optional politeness prefix is explicit; punctuation is preserved elsewhere.
  const r=interpretarConsulta(q,'es');assert.deepEqual(r,{estado:'LISTO',filtros:f},q);
 }
 for(const [q,t,e] of [['Mostrame las solicitudes docentes de suplencia aceptadas en la gestión 2026','SUPLENCIA','ACEPTADO'],['Solicitudes rechazadas de interinato de docentes gestión 2026','INTERINATO','RECHAZADO'],['Solicitudes de docentes de año sabático pendientes gestión 2026','ANIO_SABATICO','PENDIENTE']])assert.deepEqual(interpretarConsulta(q,'es'),{estado:'LISTO',filtros:{...f,tipo:t,estado:e}},q);
 assert.equal(interpretarConsulta('Cuántas solicitudes docentes se hicieron en la gestión 2026','es').calculo,'CONTAR');
 assert.equal(interpretarConsulta('Cuántas solicitudes docentes que se hicieron en la gestión 2026','es').calculo,'CONTAR');
});
test('C2R063: doce ámbitos, filtros cerrados y referencia temporal explícita',()=>{
 for(const [ambito,q] of Object.entries({correspondencia:'Oficios pendientes',especial:'Casos especiales aceptados',tramite:'Solicitudes de cambio de carrera rechazadas',docentes:'Solicitudes docentes',profesionales:'Perfiles profesionales vigentes',poa:'Plan operativo anual',actividad:'Actividades del POA ejecutadas',eventos:'Eventos institucionales realizados',ambientes:'Solicitudes de ambientes aceptadas',titulacion:'Antecedentes de titulación',investigacion:'Trabajos de investigación publicados',publicaciones:'Comunicados'})){
  const r=interpretarConsulta('Mostrame '+q+' en la gestión 2026','es');assert.equal(r.estado,'LISTO',q);assert.equal(r.filtros.ambito,ambito);assert.ok(criterios(r.filtros));
 }
 assert.equal(interpretarConsulta('Eventos institucionales gestión 2026','es').motivo,'FECHA_BASE');assert.equal(interpretarConsulta('Trabajos de investigación gestión 2026','es').motivo,'FECHA_BASE');
 assert.equal(interpretarConsulta('Eventos institucionales previstos gestión 2026','es').filtros.fechaBase,'INICIO_PREVISTO');assert.equal(interpretarConsulta('Research works published in year 2026','en').filtros.fechaBase,'PUBLICACION');
});
test('C2R063: no ejecuta condiciones no reconocidas, negaciones, escritura o fechas ambiguas',()=>{
 for(const q of ['Solicitudes docentes sin suplencia gestión 2026','Solicitudes docentes excepto suplencia gestión 2026','Solicitudes docentes gestión 2025 y 2026','Solicitudes docentes de gestión 2026 y casos especiales','Elimina casos especiales gestión 2026','Solicitudes docentes de suplencia rechazadas y aceptadas gestión 2026','Eventos institucionales publicados gestión 2026','Solicitudes docentes de María gestión 2026','Solicitudes docentes gestión 2026 periodo I','Solicitudes docentes gestión 2026; select 1'])assert.equal(interpretarConsulta(q,'es').estado,'ACLARAR',q);
 assert.equal(interpretarConsulta('Mostrame las solicitudes docentes que se hicieron','es').motivo,'GESTION');
});
test('C2R063: conteo de docentes por identidad vinculada, no por nombre ni por cantidad de solicitudes',async()=>{
 const r=interpretarConsulta('¿Cuántos docentes distintos presentaron solicitudes en la gestión 2026?','es');assert.equal(r.calculo,'CONTAR_DOCENTES');
 const parsed=interpretarConsulta('¿Cuántos docentes distintos que presentaron solicitudes de suplencia en la gestión 2026?','es');assert.equal(parsed.calculo,'CONTAR_DOCENTES');assert.equal(parsed.filtros.tipo,'SUPLENCIA');
 const body={modo:'INSTITUCIONAL',texto:'Pregunta',idioma:'es',version:0,confirmar:true,filtros:parsed.filtros,calculo:parsed.calculo};assert.ok(turno(body));assert.equal(turno({...body,filtros:{ambito:'poa',q:'',gestion:'2026'}}),null);assert.equal(turno({...body,filtros:{ambito:'docentes',q:'',gestion:'2026'}}),null);
 const filters=criterios(parsed.filtros).filtros;const scope={ambito:'docentes',documentos:false};const query=consultaBusqueda([scope],filters,null,null,false,false,true);assert.match(query.text,/count\(DISTINCT d\.id_profesional_referencia\)/);assert.match(query.text,/id_profesional_referencia IS NULL/);assert.match(query.text,/x\.relevancia>=0/);assert.match(query.text,/f\.referencia=\$14::text/);assert.equal(query.values[13],'SOLICITUD_INDIVIDUAL');assert.throws(()=>consultaBusqueda([{...scope,documentos:true}],filters,null,null,false,false,true));
 const repo=new BusquedaRepository();assert.deepEqual(await repo.contarDocentes({query:async()=>({rows:[]})},scope,filters),{total:'0',sinIdentidad:'0',rows:[]});
 await assert.rejects(repo.contarDocentes({query:async()=>({rows:[{total:'3',sinIdentidad:'2'},{total:'4',sinIdentidad:'2'}]})},scope,filters));
 assert.match(textoInstitucional({fuentes:[],limitado:false,total:'2',sinIdentidad:'1',calculo:'CONTAR_DOCENTES'},'es'),/no puede determinarse exactamente/);
});
test('C2R063: revalida conteo de identidades y oculta historial si cambia evidencia o permiso',async()=>{
 let rights=[ASISTENTE,BUSCAR,config('docentes').leer],total='2',missing='0';const messages=[],sources=[];let calls=0;
 const access={withPermissionContext:async(_h,_p,fn)=>fn({},'1',rights)};
 const repo={condiciones:async()=>({id:'1',version:'beta-r061b-1',audio:false}),propia:async()=>({id:'10',titulo:'Chat',version:messages.length}),audit:async()=>{},insertar:async(_c,id,n,emisor,texto,modo,respondido,modelo)=>{const m={id:String(n),numero:n,emisor,texto,modo,respondido,modelo,fecha:'2026-12-04'};messages.push(m);return m.id;},vincular:async(_c,_a,_id,m,f,r,sello)=>{sources.push({id:'1',mensaje:m,tipo:'CONSULTA',consulta:'CU31_BUSQUEDA_REGISTROS_V1',raiz:null,ambito:null,recurso:null,criterios:{filtros:f,sello,calculo:r.calculo}});},mensajes:async()=>messages,fuentes:async()=>sources};
 const fail=()=>{throw Error('Unexpected provider or lookup');};const search={contarDocentes:async()=>{calls++;return {rows:[],total,sinIdentidad:missing};},buscar:fail,contar:fail};const service=new AsistenteService(access,repo,search,{responder:fail,groq:{responder:fail}});
 const q='Cuantos docentes distintos que presentaron solicitudes en la gestion 2026';const parsed=await service.interpretar('h','10',{texto:q,idioma:'es',version:0});assert.equal(parsed.calculo,'CONTAR_DOCENTES');rights=[ASISTENTE,BUSCAR];const body={modo:'INSTITUCIONAL',texto:q,idioma:'es',version:0,confirmar:true,filtros:parsed.filtros,calculo:parsed.calculo};await assert.rejects(service.enviar('h','10',body));assert.equal(calls,0);rights.push(config('docentes').leer);await service.enviar('h','10',body);assert.equal((await service.detalle('h','10')).mensajes[1].oculto,false);missing='1';assert.ok((await service.detalle('h','10')).mensajes.every(m=>m.oculto));missing='0';rights=[ASISTENTE,BUSCAR];assert.ok((await service.detalle('h','10')).mensajes.every(m=>m.oculto));
});
