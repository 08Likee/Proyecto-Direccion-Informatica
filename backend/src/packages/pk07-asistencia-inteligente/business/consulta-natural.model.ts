import {criterios,mensajeValido} from './asistente.model';
import type {Criterios,Idioma,Calculo} from './asistente.model';
import type {AmbitoBusqueda} from '../../pk06-servicios-institucionales/business/busqueda.model';
export type Interpretacion={estado:'LISTO';filtros:Criterios;calculo?:Calculo}|{estado:'ACLARAR';motivo:'GESTION'|'FECHA_BASE'|'NO_ADMITIDA'};
const no=():Interpretacion=>({estado:'ACLARAR',motivo:'NO_ADMITIDA'});
const normalize=(s:string)=>s.normalize('NFD').replace(/\p{M}/gu,'').toLowerCase().trim().replace(/\s+/g,' ').replace(/^[¿?]+\s*/,'').replace(/\s*[?.!]+$/,'');
const tipos:Record<string,string>={suplencia:'SUPLENCIA',suplencias:'SUPLENCIA',interinato:'INTERINATO',interinatos:'INTERINATO','ano sabatico':'ANIO_SABATICO','anos sabaticos':'ANIO_SABATICO',substitution:'SUPLENCIA',substitute:'SUPLENCIA',interim:'INTERINATO',sabbatical:'ANIO_SABATICO'};
const estados:Record<string,string>={aceptada:'ACEPTADO',aceptadas:'ACEPTADO',aceptado:'ACEPTADO',aceptados:'ACEPTADO',rechazada:'RECHAZADO',rechazadas:'RECHAZADO',rechazado:'RECHAZADO',rechazados:'RECHAZADO',pendiente:'PENDIENTE',pendientes:'PENDIENTE',accepted:'ACEPTADO',rejected:'RECHAZADO',pending:'PENDIENTE'};
const esTipo='suplencias?|interinatos?|anos? sabaticos?';
const esEstado='aceptad[oa]s?|rechazad[oa]s?|pendientes?';
const esPrefix=/^(?:(?:por favor,?) )?(?:(quiero saber cuantas|quiero saber cuantos|quiero contar|cuantas hay|cuantos hay|cuantas|cuantos|conta|contar|quiero saber|quiero ver|quisiera saber|mostrame|muestrame|mostrar|lista|listame|listar|dame|consulta|consultar|necesito ver|necesito saber) )?(?:(la cantidad de|el numero de|la lista de|el listado de|las|los|el|la) )?/;
const enPrefix=/^(?:(how many|count|show me|show|list|give me|i want to know|i want to see) )?(?:(the number of|the list of|the) )?/;
const scopeAliases:readonly [AmbitoBusqueda,string,string][]=[
 ['correspondencia','correspondencia|cartas|oficios|circulares|memorandos','correspondence|letters|official letters|circulars|memoranda'],
 ['especial','casos especiales|solicitudes de casos especiales','special cases|special case requests'],
 ['tramite','tramites estudiantiles|solicitudes de tramites estudiantiles|solicitudes de cambio de carrera|solicitudes de carrera paralela|solicitudes de cambio de residencia|solicitudes de exencion','student procedures|student administrative requests|degree change requests|parallel degree requests|residence change requests|exemption requests'],
 ['profesionales','perfiles profesionales|antecedentes curriculares docentes','professional profiles|faculty profiles'],
 ['poa','poa|planes operativos anuales|plan operativo anual','annual operating plans|annual operating plan'],
 ['actividad','actividades del poa|actividades poa|actividades del plan operativo anual','annual plan activities'],
 ['eventos','eventos institucionales|eventos','institutional events|events'],
 ['ambientes','solicitudes de ambientes|solicitudes de reserva de ambientes','room requests|room reservation requests'],
 ['titulacion','antecedentes de titulacion|registros de titulacion','degree records|graduation records'],
 ['investigacion','trabajos de investigacion|antecedentes de investigacion','research works|research records'],
 ['publicaciones','publicaciones institucionales|publicaciones|comunicados|cronogramas|talleres publicados','institutional publications|publications|announcements|schedules|published workshops'],
];
const aliasTypes:Record<string,string>={cartas:'CARTA',oficios:'OFICIO',circulares:'CIRCULAR',memorandos:'MEMORANDO',letters:'CARTA','official letters':'OFICIO',circulars:'CIRCULAR',memoranda:'MEMORANDO','solicitudes de cambio de carrera':'CAMBIO_CARRERA','solicitudes de carrera paralela':'CARRERA_PARALELA','solicitudes de cambio de residencia':'CAMBIO_RESIDENCIA','solicitudes de exencion':'EXENCION','degree change requests':'CAMBIO_CARRERA','parallel degree requests':'CARRERA_PARALELA','residence change requests':'CAMBIO_RESIDENCIA','exemption requests':'EXENCION',comunicados:'COMUNICADO',cronogramas:'CRONOGRAMA','talleres publicados':'TALLER',announcements:'COMUNICADO',schedules:'CRONOGRAMA','published workshops':'TALLER'};
const extraStates:Record<string,string>={...estados,respondida:'RESPONDIDA',respondidas:'RESPONDIDA',informativa:'INFORMATIVA',informativas:'INFORMATIVA',vigentes:'VIGENTE',archivados:'ARCHIVADO','en ejecucion':'EN_EJECUCION',ejecutadas:'EJECUTADO','no ejecutadas':'NO_EJECUTADO','en proceso':'EN_PROCESO',titulados:'TITULADO',answered:'RESPONDIDA',informational:'INFORMATIVA',active:'VIGENTE',archived:'ARCHIVADO','in progress':'EN_EJECUCION',completed:'EJECUTADO',graduated:'TITULADO'};
const esc=(v:string)=>v.replace(/[.*+?^${}()|[\]\\]/g,'\\$&');
const alternatives=(values:string[])=>values.sort((a,b)=>b.length-a.length).map(esc).join('|');
const statesPattern=alternatives(Object.keys(extraStates));
export function interpretarConsulta(texto:unknown,idioma:Idioma):Interpretacion{
 if(!mensajeValido(texto))return no();
 const es=idioma==='es';let s=normalize(texto);const pre=(es?esPrefix:enPrefix).exec(s)!;s=s.slice(pre[0].length);
 let contar=/^(?:cuantas|cuantos|conta|contar|quiero contar|quiero saber cuant|how many|count)/.test(pre[1]??'')||/^(?:la cantidad de|el numero de|the number of)$/.test(pre[2]??'');
 let gestion:string|undefined;let academic=false;let explicitCalendar=false;const year=(es?/(?: (?:en|durante|de|del|para|correspondientes a) (?:la )?| )(?:gestion(?: academica)? )([1-9]\d{3})$/:/(?: (?:in|during|for|of) (?:the )?| )(?:academic year|calendar year|year) ([1-9]\d{3})$/).exec(s);
 if(year){gestion=year[1];academic=/gestion academica|academic year/.test(year[0]);explicitCalendar=!es&&!academic;s=s.slice(0,year.index);}
 // An unqualified year is not necessarily the academic period or the date of receipt.
 else if((es?/ (?:en|durante|de|del|para) (?:el ano )?[1-9]\d{3}$/:/ (?:in|during|for|of) (?:the )?(?:year )?[1-9]\d{3}$/).test(s)){s=s.replace(es?/ (?:en|durante|de|del|para) (?:el ano )?[1-9]\d{3}$/:/ (?:in|during|for|of) (?:the )?(?:year )?[1-9]\d{3}$/,'');}
 let f:Criterios|undefined;let personas=false;let fechaBase:string|undefined;
 // Only explicit, fully consumed clauses. No token deletion based on unknown words.
 if(es){
  s=s.replace(/ (?:(?:que )?se hayan presentado|(?:que )?se presentaron|(?:que )?se hicieron|(?:que )?se han hecho|(?:que )?se realizaron|(?:que )?se registraron|(?:que )?fueron presentadas|(?:que )?fueron registradas|(?:que )?se han presentado|(?:que )?se han registrado|presentad[oa]s?|registrad[oa]s?|existentes)$/,'');
  const people=new RegExp(`^docentes(?: distintos| unicos)? (?:(?:que )?(?:presentaron|enviaron|hicieron|registraron|solicitaron) (?:alguna |una |las )?solicitudes?(?: de (${esTipo}))?(?: (${esEstado}))?)$`).exec(s);
  if(people&&contar){personas=true;f={ambito:'docentes',q:'',naturalezaDocente:'SOLICITUD_INDIVIDUAL',...(people[1]?{tipo:tipos[people[1]]}:{}),...(people[2]?{estado:estados[people[2]]}:{})};}
  const docente=new RegExp(`^solicitudes(?: (${esEstado}))?(?: de (${esTipo}))?(?: de docentes?| docentes?| del docente)?(?: de (${esTipo}))?(?: (${esEstado}))?$`).exec(s);
  if(!f&&docente&&(/\bdocentes?\b/.test(s)||docente[2]||docente[3])&&!(docente[2]&&docente[3])&&!(docente[1]&&docente[4]))f={ambito:'docentes',q:'',naturalezaDocente:'SOLICITUD_INDIVIDUAL',...((docente[2]||docente[3])?{tipo:tipos[docente[2]||docente[3]]}:{}),...((docente[1]||docente[4])?{estado:estados[docente[1]||docente[4]]}:{})};
 }else{
  s=s.replace(/ (?:submitted|registered|existing|that were submitted|that were registered)$/,'');
  const people=/^(?:distinct |unique )?(?:faculty members|teachers) who (?:submitted|filed) (?:a |any )?(?:(accepted|rejected|pending) )?(?:(substitution|substitute|interim|sabbatical) )?requests?$/.exec(s);
  if(people&&contar){personas=true;f={ambito:'docentes',q:'',naturalezaDocente:'SOLICITUD_INDIVIDUAL',...(people[1]?{estado:estados[people[1]]}:{}),...(people[2]?{tipo:tipos[people[2]]}:{})};}
  const docente=/^(?:(accepted|rejected|pending) )?(?:(substitution|substitute|interim|sabbatical) )?(?:faculty|teacher) requests(?: (accepted|rejected|pending))?$/.exec(s);
  if(!f&&docente&&!(docente[1]&&docente[3]))f={ambito:'docentes',q:'',naturalezaDocente:'SOLICITUD_INDIVIDUAL',...((docente[1]||docente[3])?{estado:estados[docente[1]||docente[3]]}:{}),...(docente[2]?{tipo:tipos[docente[2]]}:{})};
 }
 if(!f){
  for(const [ambito,spanish,english] of scopeAliases){const alias=es?spanish:english;
   const date=ambito==='eventos'?(es?'planificados|previstos|realizados':'planned|actual'):ambito==='investigacion'?(es?'realizados|publicados':'completed|published'):'';
   const m=new RegExp(`^(?:(${statesPattern}) )?(${alias})(?: (${statesPattern}${date?'|'+date:''}))?$`).exec(s);if(!m||m[1]&&m[3])continue;
   const word=m[1]||m[3]||'';
   if(ambito==='eventos'&&/^(planificados|previstos|planned|realizados|actual)$/.test(word))fechaBase=/^(realizados|actual)$/.test(word)?'INICIO_REAL':'INICIO_PREVISTO';
   if(ambito==='investigacion'&&/^(realizados|completed|publicados|published)$/.test(word))fechaBase=/^(publicados|published)$/.test(word)?'PUBLICACION':'REALIZACION';
   const estado=word&&!fechaBase?extraStates[word]:undefined;
   if(word&&!estado&&!fechaBase)continue;
   f={ambito,q:'',...(aliasTypes[m[2]]?{tipo:aliasTypes[m[2]]}:{}),...(estado?{estado}:{}),...(fechaBase?{fechaBase}:{})};break;
  }
 }
 if(!f)return no();
 if(!gestion)return {estado:'ACLARAR',motivo:'GESTION'};
 const academicScope=['docentes','especial','tramite','titulacion'].includes(f.ambito);
 if(academic&&!academicScope||explicitCalendar&&academicScope)return {estado:'ACLARAR',motivo:'GESTION'};
 if((f.ambito==='eventos'||f.ambito==='investigacion')&&!fechaBase)return {estado:'ACLARAR',motivo:'FECHA_BASE'};
 f.gestion=gestion;if(!criterios(f))return no();
 return {estado:'LISTO',filtros:f,...(contar?{calculo:personas?'CONTAR_DOCENTES' as const:'CONTAR' as const}:{})};
}
