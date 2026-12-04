import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createRequire} from 'node:module';
import {fileURLToPath} from 'node:url';
const require=createRequire(import.meta.url);require('ts-node').register({project:fileURLToPath(new URL('../backend/tsconfig.json',import.meta.url)),transpileOnly:true});
const {AsistenteService}=require('../backend/src/packages/pk07-asistencia-inteligente/business/asistente.service.ts');
const {AsistenteRepository}=require('../backend/src/packages/pk07-asistencia-inteligente/data/asistente.repository.ts');
const {VERSION_CONDICIONES,aceptarDatos,tituloDatos}=require('../backend/src/packages/pk07-asistencia-inteligente/business/condiciones.model.ts');
const {ASISTENTE}=require('../backend/src/packages/pk07-asistencia-inteligente/business/asistente.model.ts');
import {blocks,cells,relation} from '../frontend/src/packages/pk07-asistencia-inteligente/assistant-format.ts';
const read=p=>readFileSync(new URL('../'+p,import.meta.url),'utf8');
const v=VERSION_CONDICIONES,accept=(audio=true)=>({version:v,aceptar:true,audio});
const body={modo:'GENERAL',texto:'Pregunta ficticia',idioma:'es',version:0,confirmar:true,consentimientoGroq:true};
const audio=Buffer.from([0x1a,0x45,0xdf,0xa3,...Array(24).fill(0)]);
const meta=encodeURIComponent(JSON.stringify({consentimiento:true,idioma:'es',version:0}));
const status=n=>e=>e.getStatus?.()===n||e.status===n;
function fixture(){
 let seq=0;const state={actor:'1',allowed:true,history:[],chat:{id:'10',titulo:'Conversación / Conversation',fecha:'2026-12-04',version:0},remote:0,reads:0,writes:0,audit:[]};
 const access={withPermissionContext:async(_h,p,fn)=>{assert.equal(p,ASISTENTE);if(!state.allowed)throw Object.assign(Error('denied'),{status:403});return fn({},state.actor,[ASISTENTE]);}};
 const repo={condiciones:async(_c,a,version)=>state.history.find(x=>x.actor===a&&x.version===version&&!x.revoked)??null,
 aceptar:async(_c,a,version,audio)=>{state.history.push({id:String(++seq),actor:a,version,audio,fecha:'2026-12-04',revoked:false});},
 revocar:async(_c,a,version)=>{for(const x of state.history)if(x.actor===a&&x.version===version&&!x.revoked)x.revoked=true;},
 propia:async(_c,a,id)=>{state.reads++;return a==='1'&&id==='10'?{...state.chat}:undefined;},
 listar:async()=>{state.reads++;return [];},
 crear:async()=>{state.writes++;return '10';},
 renombrar:async(_c,a,id,prev,title)=>{assert.equal(a,'1');assert.equal(id,'10');if(state.chat.titulo!==prev)return false;state.chat.titulo=title;state.writes++;return true;},
 insertar:async()=>{state.writes++;return String(state.writes);},audit:async(_c,a,op,id)=>state.audit.push({a,op,id})};
 const groq={disponible:()=>true,responder:async()=>{state.remote++;return {texto:'Respuesta ficticia',modelo:'groq:test'};},transcribir:async()=>{state.remote++;return {texto:'Transcripción ficticia'};}};
 return {state,repo,groq,service:new AsistenteService(access,repo,{}, {groq,disponible:()=>false})};
}
test('C2R061b: contrato de condiciones exacto, versión vigente y autorización separada del audio',()=>{
 assert.deepEqual(aceptarDatos(accept(false)),{version:v,audio:false});for(const x of [{...accept(),version:'old'},{...accept(),aceptar:false},{...accept(),audio:'true'},{...accept(),actor:'1'},null])assert.equal(aceptarDatos(x),null);
 assert.deepEqual(tituloDatos({anterior:'Conversación / Conversation',titulo:'Aprendiendo UML'}),{anterior:'Conversación / Conversation',titulo:'Aprendiendo UML'});for(const x of ['',' x','x\n','a'.repeat(101),'x\u202ey'])assert.equal(tituloDatos({anterior:'A',titulo:x}),null);
});
test('C2R061b: sin aceptación no consulta, crea, transcribe ni llama al modelo; aceptación propia idempotente',async()=>{
 const {state,service}=fixture();assert.equal((await service.condiciones('h')).aceptacion,null);
 await assert.rejects(service.listar('h',{}),status(403));await assert.rejects(service.crear('h',{}),status(403));await assert.rejects(service.enviar('h','10',body),status(403));await assert.rejects(service.transcribir('h','10',meta,audio),status(403));assert.equal(state.reads+state.writes+state.remote,0);
 const first=await service.aceptar('h',accept(false));assert.equal(first.aceptacion.audio,false);assert.equal((await service.aceptar('h',accept(false))).aceptacion.id,first.aceptacion.id);assert.equal(state.history.length,1);
 await assert.rejects(service.transcribir('h','10',meta,audio),status(403));assert.equal(state.remote,0);
 state.actor='2';assert.equal((await service.condiciones('h')).aceptacion,null);await assert.rejects(service.listar('h',{}),status(403));state.actor='1';assert.equal((await service.condiciones('h')).aceptacion.id,first.aceptacion.id);
 state.allowed=false;await assert.rejects(service.aceptar('h',accept()),status(403));assert.equal(state.history.length,1);
});
test('C2R061b: cambio de audio y revocación conservan evidencia; autorización retirada durante red no persiste ni devuelve resultado',async()=>{
 const {state,service,groq}=fixture();await service.aceptar('h',accept(false));await service.aceptar('h',accept(true));assert.equal(state.history.length,2);assert.equal(state.history[0].revoked,true);
 assert.deepEqual(await service.transcribir('h','10',meta,audio),{texto:'Transcripción ficticia'});assert.equal(state.writes,0);
 groq.responder=async()=>{await service.revocar('h',{version:v});await service.aceptar('h',accept());return {texto:'No persistir',modelo:'groq:test'};};await assert.rejects(service.enviar('h','10',body),status(403));assert.equal(state.writes,0);
 groq.transcribir=async()=>{await service.aceptar('h',accept(false));return {texto:'No devolver'};};await assert.rejects(service.transcribir('h','10',meta,audio),status(403));assert.equal(state.writes,0);
 await service.revocar('h',{version:v});assert.equal((await service.condiciones('h')).aceptacion,null);assert.ok(state.history.every(x=>x.revoked));
});
test('C2R061b: renombrar es del titular, con comparación anterior y auditoría sin título',async()=>{
 const {state,service}=fixture();await service.aceptar('h',accept());const req={anterior:state.chat.titulo,titulo:'Aprendiendo UML'};const r=await service.renombrar('h','10',req);assert.equal(r.titulo,req.titulo);assert.equal(r.version,0);assert.deepEqual(state.audit,[{a:'1',op:'RENOMBRAR_CONVERSACION',id:'10'}]);await assert.rejects(service.renombrar('h','10',req),status(409));
 state.actor='2';await service.aceptar('h',accept());await assert.rejects(service.renombrar('h','10',{anterior:req.titulo,titulo:'Ajena'}),status(404));assert.equal(state.chat.titulo,req.titulo);assert.equal(state.writes,1);
});
test('C2R061b: tabla preserva barras escapadas, código y filas irregulares sin reasignar celdas',()=>{
 assert.deepEqual(cells('| A | `Cliente | Pedido` | x \\| y |'),['A','`Cliente | Pedido`','x | y']);
 const r=blocks('| Relación | Ejemplo |\n| --- | --- |\n| Asociación | `Cliente | Pedido` |\n| Agregación | Equipo \\| Jugador |\n| Irregular | A | B |\n| Composición | Casa |\n\nTexto');assert.equal(r[0].kind,'table');assert.deepEqual(r[0].rows,[['Relación','Ejemplo'],['Asociación','`Cliente | Pedido`'],['Agregación','Equipo | Jugador'],['| Irregular | A | B |'],['Composición','Casa']]);assert.deepEqual(r[0].invalidRows,[3]);assert.equal(r[1].kind,'paragraph');assert.deepEqual(relation('text',['Persona | relación | Empresa']),['Persona','relación','Empresa']);assert.equal(relation('text',['<script> | x | B']),null);assert.equal(relation('text',['cat | grep | sort']),null);
});
test('C2R061b: repositorio parametrizado, diseño físico aprobado y privilegios de columna acotados',async()=>{
 const calls=[];const c={query:async(q,p)=>{calls.push({q,p});return {rows:[],rowCount:1};}};const repo=new AsistenteRepository();await repo.condiciones(c,'1',v);await repo.aceptar(c,'1',v,false);await repo.revocar(c,'1',v);await repo.renombrar(c,'1','10','A','B');assert.ok(calls.every(x=>x.p[0]==='1'));assert.match(calls[0].q,/fecha_revocacion IS NULL/);assert.match(calls[2].q,/id_cuenta=\$1::bigint AND version_condiciones=\$2::varchar AND fecha_revocacion IS NULL/);assert.match(calls[3].q,/id_cuenta=\$1::bigint AND id_conversacion=\$2::bigint AND titulo_conversacion=\$3::text/);
 const sql=read('database/migrations/038_condiciones_asistente_beta.sql');assert.match(sql,/5433/);assert.match(sql,/CREATE UNIQUE INDEX[^\n]+WHERE fecha_revocacion IS NULL/);assert.match(sql,/REFERENCES seguridad\.cuenta_personal\(id_cuenta\) ON UPDATE RESTRICT ON DELETE RESTRICT/);assert.match(sql,/GRANT UPDATE\(titulo_conversacion\)/);assert.doesNotMatch(sql,/INSERT INTO asistencia\.aceptacion_condiciones|GRANT[^;\n]*DELETE|GRANT\s+UPDATE ON asistencia\.conversacion/i);
 const ui=read('frontend/src/packages/pk07-asistencia-inteligente/AssistantChat.tsx'),voice=read('frontend/src/packages/pk07-asistencia-inteligente/GroqVoiceControls.tsx');assert.match(ui,/Completá al menos un criterio/);assert.match(ui,/setPolicy\(p\)/);assert.doesNotMatch(ui,/localStorage|sessionStorage|Confirmo que el mensaje es ficticio/);assert.match(voice,/getByteTimeDomainData/);assert.match(voice,/void transcribe\(c,b\)/);assert.match(voice,/getTracks\(\)\.forEach\(t=>t\.stop\(\)\)/);assert.match(voice,/cancelAnimationFrame/);
});
