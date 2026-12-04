import {BadRequestException,ConflictException,ForbiddenException,Injectable,NotFoundException} from '@nestjs/common';
import type {PoolClient} from 'pg';
import {AccessService} from '../../pk01-usuarios-seguridad/business/access.service';
import {BusquedaRepository} from '../../pk06-servicios-institucionales/data/busqueda.repository';
import {ambitoValido,ambitosPermitidos,config} from '../../pk06-servicios-institucionales/business/busqueda.model';
import {AsistenteRepository} from '../data/asistente.repository';
import type {Conversacion,Mensaje,Fuente} from '../data/asistente.repository';
import {ASISTENTE,MAX_TURNOS,MAX_FUENTES,idChat,mensajeValido,turno,criterios,pagina,resultado,fuenteMinima,selloResultado,textoInstitucional,textoCriterios,textoOperacion,textoIndisponible} from './asistente.model';
import type {Turno,Resultado,FuenteMinima,Criterios,Calculo} from './asistente.model';
import {audioValido} from './proveedor-groq';
import {GeneralLocal} from './proveedor-general';
import type {RespuestaGeneral} from './proveedor-general';
import {formatoImportacion,extraerDocumentoLocal} from '../../../infrastructure/document-extraction/local-extractor';
import {leerNombre} from '../../pk02-documental-solicitudes/business/archivos.model';
import {sha256} from '../../../infrastructure/storage/private-files';
import {analizar,seleccion,selloAnalisis,textoAnalisis,MAX_DOCUMENTOS_CHAT} from './analisis-documental.model';
import type {Idioma} from './asistente.model';
import {interpretarConsulta} from './consulta-natural.model';
import {VERSION_CONDICIONES,aceptarDatos,tituloDatos} from './condiciones.model';
type Visible={id:string;numero:number;emisor:string;texto:string|null;modo:string|null;fecha:string;modelo:string|null;respondido:string|null;oculto:boolean;fuentes:FuenteMinima[];documento?:{id:string;nombre:string}};
const visible=(m:Mensaje,fuentes:FuenteMinima[]=[]):Visible=>({...m,oculto:false,fuentes});
// A redacted turn reveals neither the query nor the previous answer/model/source identifiers.
const oculto=(m:Mensaje):Visible=>({id:m.id,numero:m.numero,emisor:m.emisor,texto:null,modo:null,fecha:m.fecha,modelo:null,respondido:m.respondido,oculto:true,fuentes:[]});
@Injectable()
export class AsistenteService{
 constructor(private readonly access:AccessService,private readonly repo:AsistenteRepository,private readonly search:BusquedaRepository,private readonly general:GeneralLocal){}
 private async vigente(c:PoolClient,actor:string,audio=false){const v=await this.repo.condiciones(c,actor,VERSION_CONDICIONES);if(!v||audio&&!v.audio)throw new ForbiddenException({code:'CONDICIONES_NO_VIGENTES',message:'Condiciones de uso o autorización de audio no vigentes'});return v;}
 private autorizado<T>(a:unknown,work:(c:PoolClient,actor:string,p:readonly string[])=>Promise<T>){return this.access.withPermissionContext(a,ASISTENTE,async(c,actor,p)=>{await this.vigente(c,actor);return work(c,actor,p);});}
 condiciones(a:unknown){return this.access.withPermissionContext(a,ASISTENTE,async(c,actor)=>({version:VERSION_CONDICIONES,aceptacion:await this.repo.condiciones(c,actor,VERSION_CONDICIONES)}));}
 aceptar(a:unknown,b:unknown){const x=aceptarDatos(b);if(!x)throw new BadRequestException('Condiciones inválidas o desactualizadas');return this.access.withPermissionContext(a,ASISTENTE,async(c,actor)=>{const actual=await this.repo.condiciones(c,actor,VERSION_CONDICIONES);if(actual?.audio!==x.audio){if(actual)await this.repo.revocar(c,actor,VERSION_CONDICIONES);await this.repo.aceptar(c,actor,x.version,x.audio);}return {version:VERSION_CONDICIONES,aceptacion:await this.repo.condiciones(c,actor,VERSION_CONDICIONES)};});}
 revocar(a:unknown,b:unknown){if(!b||typeof b!=='object'||Array.isArray(b)||Object.keys(b).join(',')!=='version'||(b as {version:unknown}).version!==VERSION_CONDICIONES)throw new BadRequestException('Versión inválida');return this.access.withPermissionContext(a,ASISTENTE,async(c,actor)=>{await this.repo.revocar(c,actor,VERSION_CONDICIONES);return {version:VERSION_CONDICIONES,aceptacion:null};});}
 renombrar(a:unknown,id:unknown,b:unknown){const x=tituloDatos(b);if(!x)throw new BadRequestException('Título inválido');return this.autorizado(a,async(c,actor)=>{const chat=await this.propia(c,actor,id);if(chat.titulo!==x.anterior||!await this.repo.renombrar(c,actor,chat.id,x.anterior,x.titulo))throw new ConflictException('El título cambió');await this.repo.audit(c,actor,'RENOMBRAR_CONVERSACION',chat.id);return {...chat,titulo:x.titulo};});}
 private documentosHabilitados(){return process.env.DI_BETA_ASISTENTE_DOCUMENTAL_LOCAL==='1';}
 private async propia(c:PoolClient,actor:string,id:unknown):Promise<Conversacion>{if(!idChat(id))throw new BadRequestException('Conversación inválida');const chat=await this.repo.propia(c,actor,id);if(!chat)throw new NotFoundException('Conversación no disponible');return chat;}
 private version(chat:Conversacion,t:Pick<Turno,'version'>){if(chat.version!==t.version)throw new ConflictException('El historial cambió; revisá antes de enviar');if(chat.version>=MAX_TURNOS*2)throw new ConflictException('Límite de conversación; iniciá otra');}
 catalogo(a:unknown){return this.autorizado(a,async(c,_actor,p)=>{const scopes=ambitosPermitidos(p);const periods=scopes.some(k=>config(k).periodo)?await this.search.periodos(c):[];return {consultaNatural:scopes.length>0,generalLocal:this.general.disponible(),generalGroq:this.general.groq?.disponible()===true,vozGroq:this.general.groq?.disponible()===true,ambitos:scopes.map(k=>{const v=config(k);return {id:k,tipos:v.tipos??[],tipoLibre:v.tipoLibre??false,estados:v.estados??[],modalidades:v.modalidades??[],gestion:v.gestion,periodo:v.periodo??false,fechas:v.fechas};}),periodos:periods.slice(0,1000),periodosLimitados:periods.length>1000,adjuntos:this.documentosHabilitados(),voz:false,vozClienteExperimental:true,operaciones:false};});}
 // Read-only interpretation, bound to the owned conversation and its current version. No business data retrieved.
 interpretar(a:unknown,id:unknown,b:unknown){if(!b||typeof b!=='object'||Array.isArray(b)||Object.keys(b).sort().join(',')!=='idioma,texto,version')throw new BadRequestException('Consulta inválida');const t=b as Record<string,unknown>;const {texto,idioma,version}=t;if(!mensajeValido(texto)||(idioma!=='es'&&idioma!=='en')||typeof version!=='number'||!Number.isInteger(version)||version<0||version>MAX_TURNOS*2||version%2!==0)throw new BadRequestException('Consulta inválida');return this.autorizado(a,async(c,actor,p)=>{this.version(await this.propia(c,actor,id),{version});const r=interpretarConsulta(texto,idioma);if(r.estado==='LISTO'&&!ambitosPermitidos(p).includes(r.filtros.ambito))return {estado:'NO_AUTORIZADO' as const};return r;});}
 listar(a:unknown,q:unknown){return this.autorizado(a,async(c,actor)=>{if(!q||typeof q!=='object'||Array.isArray(q)||Object.keys(q).some(k=>k!=='pagina'))throw new BadRequestException('Página inválida');const n=pagina((q as Record<string,unknown>).pagina??'1');if(!n)throw new BadRequestException('Página inválida');const rows=await this.repo.listar(c,actor,n);return {conversaciones:rows.slice(0,25),pagina:n,haySiguiente:rows.length>25&&n<500};});}
 crear(a:unknown,b:unknown){return this.autorizado(a,async(c,actor)=>{if(!b||typeof b!=='object'||Array.isArray(b)||Object.keys(b).length!==0)throw new BadRequestException('Datos inválidos');const id=await this.repo.crear(c,actor);await this.repo.audit(c,actor,'CREAR_CONVERSACION',id);return {id,version:0};});}
 private async buscar(c:PoolClient,p:readonly string[],input:unknown,calculo?:Calculo):Promise<{filtros:Criterios;resultado:Resultado}>{const f=criterios(input);if(!f)throw new BadRequestException('Seleccioná un ámbito y criterios válidos');if(!ambitosPermitidos(p).includes(f.original.ambito))throw new ForbiddenException('Ámbito no autorizado');if(f.filtros.periodo&&!await this.search.periodo(c,f.filtros.periodo))throw new BadRequestException('Periodo no disponible');const scope={ambito:f.original.ambito,documentos:false};if(calculo==='CONTAR_DOCENTES'){const x=await this.search.contarDocentes(c,scope,f.filtros);return {filtros:f.original,resultado:{...resultado(x.rows),total:x.total,sinIdentidad:x.sinIdentidad,calculo}};}if(calculo==='CONTAR'){const x=await this.search.contar(c,scope,f.filtros);return {filtros:f.original,resultado:{...resultado(x.rows),total:x.total}};}const rows=await this.search.buscar(c,[scope],f.filtros);return {filtros:f.original,resultado:resultado(rows)};}
 // Re-run the exact bounded lookup with current permissions. No historical source data is returned if access or data changed.
 private async revalidar(c:PoolClient,p:readonly string[],sources:Fuente[]):Promise<FuenteMinima[]|null>{
  const root=sources.filter(f=>f.tipo==='CONSULTA'&&f.consulta==='CU31_BUSQUEDA_REGISTROS_V1'&&f.raiz===null&&f.ambito===null&&f.recurso===null);
  if(root.length!==1||sources.length>MAX_FUENTES+1)return null;
  const data=root[0].criterios;if(!data||typeof data!=='object'||Array.isArray(data)||!['filtros,sello','calculo,filtros,sello'].includes(Object.keys(data).sort().join(',')))return null;
  const {filtros,sello,calculo}=data as {filtros:unknown;sello:unknown;calculo?:unknown};if(calculo!==undefined&&calculo!=='CONTAR'&&calculo!=='CONTAR_DOCENTES')return null;const f=criterios(filtros);if(!f||typeof sello!=='string'||! /^[a-f0-9]{64}$/.test(sello)||!ambitosPermitidos(p).includes(f.original.ambito))return null;
  if(calculo==='CONTAR_DOCENTES'&&(f.original.ambito!=='docentes'||f.original.naturalezaDocente!=='SOLICITUD_INDIVIDUAL'))return null;
  const records=sources.filter(s=>s.id!==root[0].id);if(records.some(s=>s.tipo!=='REGISTRO'||s.raiz!==root[0].id||s.ambito!==f.original.ambito||!idChat(s.recurso)||s.criterios!==null||s.consulta!==null))return null;
  if(f.filtros.periodo&&!await this.search.periodo(c,f.filtros.periodo))return null;
  const scope={ambito:f.original.ambito,documentos:false};let current:Resultado;if(calculo==='CONTAR_DOCENTES'){const x=await this.search.contarDocentes(c,scope,f.filtros);current={...resultado(x.rows),total:x.total,sinIdentidad:x.sinIdentidad,calculo};}else if(calculo==='CONTAR'){const x=await this.search.contar(c,scope,f.filtros);current={...resultado(x.rows),total:x.total};}else current=resultado(await this.search.buscar(c,[scope],f.filtros));
  if(selloResultado(current)!==sello||records.length!==current.fuentes.length||new Set(records.map(s=>s.recurso)).size!==records.length||!current.fuentes.every(x=>records.some(s=>s.ambito===x.ambito&&s.recurso===x.id)))return null;
  return current.fuentes;
 }
 detalle(a:unknown,id:unknown){return this.autorizado(a,async(c,actor,p)=>{const chat=await this.propia(c,actor,id);const rows=await this.repo.mensajes(c,actor,chat.id);const sources=await this.repo.fuentes(c,actor,chat.id);if(rows.length>MAX_TURNOS*2||rows.length!==chat.version||sources.length>MAX_TURNOS*(MAX_FUENTES+1))throw new ConflictException('Historial no compatible con esta versión');const out:Visible[]=[];
  for(let i=0;i<rows.length;i+=2){const user=rows[i],answer=rows[i+1];if(!answer||user.numero!==i+1||answer.numero!==i+2||user.emisor!=='USUARIO'||!['ASISTENTE','SISTEMA'].includes(answer.emisor)||answer.respondido!==user.id||user.respondido!==null||user.modo!==answer.modo||sources.some(s=>s.mensaje===user.id)){out.push(oculto(user));if(answer)out.push(oculto(answer));continue;}
   const sf=sources.filter(s=>s.mensaje===answer.id);
   if(user.modo==='INSTITUCIONAL'){const current=await this.revalidar(c,p,sf);if(current===null){out.push(oculto(user),oculto(answer));continue;}out.push(visible(user),visible(answer,current));}
   else if(user.modo==='DOCUMENTAL'&&answer.emisor==='SISTEMA'){const doc=await this.documentoVigente(c,actor,chat.id,answer.id,sf);if(!doc){out.push(oculto(user),oculto(answer));continue;}out.push(visible(user),{...visible(answer),documento:{id:doc.id,nombre:doc.nombre}});}
   else if((user.modo==='GENERAL'||user.modo==='OPERACION')&&sf.length===0){out.push(visible(user),visible(answer));}else out.push(oculto(user),oculto(answer));
  }
  await this.repo.audit(c,actor,'CONSULTAR_CONVERSACION',chat.id);return {conversacion:chat,mensajes:out};});}
 fuente(a:unknown,id:unknown,mensaje:unknown,ambito:unknown,recurso:unknown){return this.autorizado(a,async(c,actor,p)=>{
  const chat=await this.propia(c,actor,id);if(!idChat(mensaje)||!ambitoValido(ambito)||!idChat(recurso))throw new BadRequestException('Referencia inválida');
  if(!ambitosPermitidos(p).includes(ambito))throw new ForbiddenException('Fuente no autorizada');
  const rows=await this.repo.mensajes(c,actor,chat.id);if(rows.length>MAX_TURNOS*2||rows.length!==chat.version)throw new ConflictException('Historial no compatible con esta versión');const i=rows.findIndex(m=>m.id===mensaje);const answer=rows[i],user=rows[i-1];
  if(!answer||!user||i%2!==1||user.numero!==i||answer.numero!==i+1||user.respondido!==null||answer.modo!=='INSTITUCIONAL'||user.modo!=='INSTITUCIONAL'||answer.emisor!=='SISTEMA'||user.emisor!=='USUARIO'||answer.respondido!==user.id)throw new NotFoundException('Fuente no disponible');
  const sources=await this.repo.fuentes(c,actor,chat.id);if(sources.length>MAX_TURNOS*(MAX_FUENTES+1)||sources.some(s=>s.mensaje===user.id))throw new NotFoundException('Fuente no disponible');
  const current=await this.revalidar(c,p,sources.filter(s=>s.mensaje===mensaje));
  if(!current?.some(s=>s.ambito===ambito&&s.id===recurso))throw new NotFoundException('Fuente no disponible o modificada');
  const found=await this.search.fuente(c,{ambito,documentos:false},recurso,null);if(!found)throw new NotFoundException('Fuente no disponible');
  await this.repo.audit(c,actor,'ABRIR_FUENTE_ASISTENTE',chat.id);return {fuente:{...fuenteMinima(found),detalle:found.detalle}};
 });}
 private async documentoVigente(c:PoolClient,actor:string,chat:string,mensaje:string,sf:Fuente[]){
  const f=sf[0];if(sf.length!==1||f.tipo!=='ARCHIVO'||!idChat(f.archivo)||f.ubicacion!=='CU31_DOCUMENTAL_V1'||f.raiz!==null||f.ambito!==null||f.recurso!==null||f.consulta!==null||f.criterios!==null)return null;
  const doc=await this.repo.originalDocumento(c,actor,chat,mensaje,f.archivo);return doc?{...doc,id:f.archivo}:null;
 }
 async original(a:unknown,id:unknown,mensaje:unknown,archivo:unknown){return this.autorizado(a,async(c,actor)=>{const chat=await this.propia(c,actor,id);if(!idChat(mensaje)||!idChat(archivo))throw new BadRequestException('Referencia inválida');const rows=await this.repo.mensajes(c,actor,chat.id),i=rows.findIndex(m=>m.id===mensaje),answer=rows[i],user=rows[i-1];if(rows.length>MAX_TURNOS*2||rows.length!==chat.version||i%2!==1||!answer||!user||user.numero!==i||answer.numero!==i+1||user.respondido!==null||answer.modo!=='DOCUMENTAL'||answer.emisor!=='SISTEMA'||user.modo!=='DOCUMENTAL'||user.emisor!=='USUARIO'||answer.respondido!==user.id)throw new NotFoundException('Documento no disponible');const sf=await this.repo.fuentes(c,actor,chat.id);if(sf.length>MAX_TURNOS*(MAX_FUENTES+1)||sf.some(s=>s.mensaje===user.id)||!sf.some(s=>s.mensaje===answer.id&&s.archivo===archivo))throw new NotFoundException('Documento no disponible');const doc=await this.documentoVigente(c,actor,chat.id,answer.id,sf.filter(s=>s.mensaje===answer.id));if(!doc||doc.id!==archivo)throw new NotFoundException('Documento no disponible');await this.repo.audit(c,actor,'ABRIR_FUENTE_ASISTENTE',chat.id);return doc;});}
 async documento(a:unknown,id:unknown,n:unknown,meta:unknown,bytes:unknown,confirmar:boolean){
  const nombre=leerNombre(n),formato=nombre&&formatoImportacion(nombre,bytes);if(!nombre||!formato||!Buffer.isBuffer(bytes)||typeof meta!=='string'||meta.length>2000||!idChat(id))throw new BadRequestException('Documento inválido');
  let raw:unknown;try{raw=JSON.parse(decodeURIComponent(meta));}catch{throw new BadRequestException('Selección inválida');}
  if(!raw||typeof raw!=='object'||Array.isArray(raw))throw new BadRequestException('Selección inválida');const x=raw as Record<string,unknown>,s=seleccion(x.seleccion),version=x.version,idioma=x.idioma;
  if(!s||typeof version!=='number'||!Number.isInteger(version)||version<0||version>=MAX_TURNOS*2||version%2!==0||!(idioma==='es'||idioma==='en')||Object.keys(x).sort().join(',')!==(confirmar?'confirmar,idioma,seleccion,sello,version':'idioma,seleccion,version')||(confirmar&&(x.confirmar!==true||typeof x.sello!=='string'||!/^[a-f0-9]{64}$/.test(x.sello))))throw new BadRequestException('Revisión inválida');
  const verificar=async(c:PoolClient,actor:string)=>{if(!this.documentosHabilitados())throw new ForbiddenException('Análisis local deshabilitado');const chat=await this.propia(c,actor,id);if(chat.version!==version)throw new ConflictException('El historial cambió');const rows=await this.repo.mensajes(c,actor,id);if(rows.length!==chat.version||rows.filter(m=>m.emisor==='USUARIO'&&m.modo==='DOCUMENTAL').length>=MAX_DOCUMENTOS_CHAT)throw new ConflictException('Límite documental');return chat;};
  const owner=await this.autorizado(a,async(c,actor)=>{await verificar(c,actor);return {actor,aceptacion:(await this.vigente(c,actor)).id};});
  const e=await extraerDocumentoLocal(nombre,bytes);if(e.estado!=='EXTRAIDO')throw new BadRequestException('Documento no extraído: '+e.codigo);const r=analizar(e,s);if(!r)throw new BadRequestException('Seleccioná una hoja, columna y rango válidos');
  const sello=selloAnalisis(nombre,sha256(bytes),version,s,r,idioma);
  return this.autorizado(a,async(c,actor)=>{if(actor!==owner.actor||(await this.vigente(c,actor)).id!==owner.aceptacion)throw new ForbiddenException('Operación no autorizada');const chat=await verificar(c,actor);if(!confirmar)return {nombre,version:chat.version,sello,resultado:r,texto:textoAnalisis(nombre,r,idioma)};
   if(x.sello!==sello)throw new ConflictException('La revisión no coincide con el original');
   const pregunta=idioma==='es'?'Análisis documental confirmado: ':'Confirmed document analysis: ';const text=pregunta+nombre+' · '+(s.operacion==='LEER'?'LEER':`${s.hoja} ${s.columna}${s.desde}:${s.columna}${s.hasta}`);const answer=textoAnalisis(nombre,r,idioma);
   const u=await this.repo.insertar(c,id,version+1,'USUARIO',text,'DOCUMENTAL',null,null);const m=await this.repo.insertar(c,id,version+2,'SISTEMA',answer,'DOCUMENTAL',u,null);const archivo=await this.repo.guardarDocumento(c,actor,id,u,m,nombre,formato,bytes);await this.repo.audit(c,actor,'REGISTRAR_TURNO_ASISTENTE',id);
   const fecha=new Date().toISOString();return {version:version+2,mensajes:[visible({id:u,numero:version+1,emisor:'USUARIO',texto:text,modo:'DOCUMENTAL',fecha,modelo:null,respondido:null}),{...visible({id:m,numero:version+2,emisor:'SISTEMA',texto:answer,modo:'DOCUMENTAL',fecha,modelo:null,respondido:u}),documento:{id:archivo,nombre}}]};
  });
 }
 async transcribir(a:unknown,id:unknown,meta:unknown,bytes:unknown){
  if(!idChat(id)||!audioValido(bytes)||typeof meta!=='string'||meta.length>300)throw new BadRequestException('Audio inválido');
  let raw:unknown;try{raw=JSON.parse(decodeURIComponent(meta));}catch{throw new BadRequestException('Consentimiento inválido');}
  if(!raw||typeof raw!=='object'||Array.isArray(raw))throw new BadRequestException('Consentimiento inválido');const x=raw as Record<string,unknown>;
  if(Object.keys(x).sort().join(',')!=='consentimiento,idioma,version'||x.consentimiento!==true||!(x.idioma==='es'||x.idioma==='en')||typeof x.version!=='number'||!Number.isInteger(x.version)||x.version<0||x.version>=MAX_TURNOS*2||x.version%2!==0)throw new BadRequestException('Consentimiento inválido');
  const version=x.version,idioma=x.idioma;
  const check=async(c:PoolClient,actor:string)=>{const acceptance=await this.vigente(c,actor,true);const chat=await this.propia(c,actor,id);if(!this.general.groq?.disponible())throw new ForbiddenException('Transcripción externa deshabilitada');if(chat.version!==version)throw new ConflictException('El historial cambió');return {actor,aceptacion:acceptance.id};};
  const owner=await this.autorizado(a,check);const result=await this.general.groq.transcribir(bytes,idioma);
  return this.autorizado(a,async(c,actor)=>{const latest=await check(c,actor);if(actor!==owner.actor||latest.aceptacion!==owner.aceptacion)throw new ForbiddenException('Operación no autorizada');return result;});
 }
 async enviar(a:unknown,id:unknown,b:unknown){const t=turno(b);if(!t)throw new BadRequestException('Revisá el mensaje, modo, criterios y confirmación');if(!idChat(id))throw new BadRequestException('Conversación inválida');
  let generated:RespuestaGeneral|null=null,remoteOwner:string|null=null,remoteAcceptance:string|null=null;
  if(t.modo==='GENERAL'&&t.consentimientoGroq===true){
   const owner=await this.autorizado(a,async(c,actor)=>{this.version(await this.propia(c,actor,id),t);if(!this.general.groq?.disponible())throw new ForbiddenException('IA externa deshabilitada');return {actor,aceptacion:(await this.vigente(c,actor)).id};});
   generated=await this.general.groq.responder(t.texto,t.idioma);remoteOwner=owner.actor;remoteAcceptance=owner.aceptacion;
  }
  else if(t.modo==='GENERAL'&&t.consentimientoLocal===true&&this.general.disponible()){
   // No network call under the database authorization lock; revalidate ownership and version again before persisting.
   const owner=await this.autorizado(a,async(c,actor)=>{this.version(await this.propia(c,actor,id),t);return {actor,aceptacion:(await this.vigente(c,actor)).id};});remoteOwner=owner.actor;remoteAcceptance=owner.aceptacion;
   generated=await this.general.responder(t.texto,t.idioma);
  }
  return this.autorizado(a,async(c,actor,p)=>{if(remoteOwner!==null&&(actor!==remoteOwner||(await this.vigente(c,actor)).id!==remoteAcceptance||(t.consentimientoGroq===true&&!this.general.groq?.disponible())))throw new ForbiddenException('Operación no autorizada');const chat=await this.propia(c,actor,id);this.version(chat,t);let r:Resultado|null=null;let f:Criterios|null=null;let texto:string,emisor:'ASISTENTE'|'SISTEMA',modelo:string|null=null;
   if(t.modo==='INSTITUCIONAL'){const found=await this.buscar(c,p,t.filtros,t.calculo);r=found.resultado;f=found.filtros;texto=textoInstitucional(r,t.idioma);texto+='\n'+textoCriterios(f,t.idioma);emisor='SISTEMA';}
   else if(t.modo==='OPERACION'){texto=textoOperacion(t.idioma);emisor='SISTEMA';}
   else if(generated){texto=generated.texto;modelo=generated.modelo;emisor='ASISTENTE';}
   else{texto=textoIndisponible(t.idioma);emisor='SISTEMA';}
   const u=await this.repo.insertar(c,chat.id,chat.version+1,'USUARIO',t.texto,t.modo,null,null,t.canal??'TEXTO');
   const m=await this.repo.insertar(c,chat.id,chat.version+2,emisor,texto,t.modo,u,modelo);
   if(r&&f)await this.repo.vincular(c,actor,chat.id,m,f,r,selloResultado(r));
   await this.repo.audit(c,actor,'REGISTRAR_TURNO_ASISTENTE',chat.id);
   const fecha=new Date().toISOString();return {version:chat.version+2,mensajes:[visible({id:u,numero:chat.version+1,emisor:'USUARIO',texto:t.texto,modo:t.modo,fecha,modelo:null,respondido:null}),visible({id:m,numero:chat.version+2,emisor,texto,modo:t.modo,fecha,modelo,respondido:u},r?.fuentes??[])]};
  });
 }
}
