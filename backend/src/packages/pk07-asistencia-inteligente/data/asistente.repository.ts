import {Injectable} from '@nestjs/common';
import type {PoolClient} from 'pg';
import {PrivateFiles} from '../../../infrastructure/storage/private-files';
import type {Formato} from '../../../infrastructure/document-extraction/local-extractor';
import type {Aceptacion} from '../business/condiciones.model';
import type {Modo,Criterios,Resultado} from '../business/asistente.model';
export type Conversacion={id:string;titulo:string;fecha:string;version:number};
export type Mensaje={id:string;numero:number;emisor:string;texto:string;modo:string|null;fecha:string;modelo:string|null;respondido:string|null};
export type Fuente={id:string;mensaje:string;tipo:string;ambito:string|null;recurso:string|null;consulta:string|null;criterios:unknown;raiz:string|null;archivo?:string|null;ubicacion?:string|null};
const base=`SELECT v.id_conversacion::text id,v.titulo_conversacion titulo,v.fecha_creacion fecha,coalesce((SELECT max(m.numero_mensaje) FROM asistencia.mensaje_conversacion m WHERE m.id_conversacion=v.id_conversacion),0)::int version FROM asistencia.conversacion v WHERE v.id_cuenta=$1::bigint`;
@Injectable()
export class AsistenteRepository{
 private readonly storage=new PrivateFiles();
 async condiciones(c:PoolClient,actor:string,version:string){return (await c.query<Aceptacion>(`SELECT id_aceptacion::text id,version_condiciones version,fecha_aceptacion fecha,autoriza_audio_externo audio FROM asistencia.aceptacion_condiciones WHERE id_cuenta=$1::bigint AND version_condiciones=$2::varchar AND fecha_revocacion IS NULL`,[actor,version])).rows[0]??null;}
 async aceptar(c:PoolClient,actor:string,version:string,audio:boolean){await c.query(`INSERT INTO asistencia.aceptacion_condiciones(id_cuenta,version_condiciones,fecha_aceptacion,autoriza_audio_externo) VALUES($1::bigint,$2::varchar,clock_timestamp(),$3::boolean)`,[actor,version,audio]);}
 async revocar(c:PoolClient,actor:string,version:string){await c.query(`UPDATE asistencia.aceptacion_condiciones SET fecha_revocacion=clock_timestamp() WHERE id_cuenta=$1::bigint AND version_condiciones=$2::varchar AND fecha_revocacion IS NULL`,[actor,version]);}
 async renombrar(c:PoolClient,actor:string,id:string,anterior:string,titulo:string){return (await c.query(`UPDATE asistencia.conversacion SET titulo_conversacion=$4::text WHERE id_cuenta=$1::bigint AND id_conversacion=$2::bigint AND titulo_conversacion=$3::text`,[actor,id,anterior,titulo])).rowCount===1;}
 async listar(c:PoolClient,actor:string,pagina:number){return (await c.query<Conversacion>(base+' ORDER BY v.id_conversacion DESC LIMIT 26 OFFSET $2::integer',[actor,(pagina-1)*25])).rows;}
 async propia(c:PoolClient,actor:string,id:string){return (await c.query<Conversacion>(base+' AND v.id_conversacion=$2::bigint',[actor,id])).rows[0];}
 async crear(c:PoolClient,actor:string){return (await c.query<{id:string}>(`INSERT INTO asistencia.conversacion(titulo_conversacion,fecha_creacion,id_cuenta) VALUES('Conversación / Conversation',clock_timestamp(),$1::bigint) RETURNING id_conversacion::text id`,[actor])).rows[0].id;}
 async mensajes(c:PoolClient,actor:string,id:string){return (await c.query<Mensaje>(`SELECT m.id_mensaje::text id,m.numero_mensaje numero,m.tipo_emisor emisor,m.contenido_mensaje texto,m.ambito_consulta modo,m.fecha_mensaje fecha,m.referencia_modelo modelo,m.id_mensaje_respondido::text respondido FROM asistencia.mensaje_conversacion m JOIN asistencia.conversacion v USING(id_conversacion) WHERE v.id_cuenta=$1::bigint AND v.id_conversacion=$2::bigint ORDER BY m.numero_mensaje LIMIT 101`,[actor,id])).rows;}
 async fuentes(c:PoolClient,actor:string,id:string){return (await c.query<Fuente>(`SELECT f.id_fuente_mensaje::text id,f.id_mensaje::text mensaje,f.tipo_fuente tipo,f.tipo_recurso ambito,f.id_recurso recurso,f.referencia_consulta consulta,f.criterios_consulta criterios,f.id_fuente_consulta::text raiz,f.id_archivo::text archivo,f.referencia_ubicacion_origen ubicacion FROM asistencia.fuente_mensaje f JOIN asistencia.mensaje_conversacion m USING(id_mensaje) JOIN asistencia.conversacion v USING(id_conversacion) WHERE v.id_cuenta=$1::bigint AND v.id_conversacion=$2::bigint ORDER BY f.id_fuente_mensaje LIMIT 301`,[actor,id])).rows;}
 async insertar(c:PoolClient,id:string,numero:number,emisor:'USUARIO'|'ASISTENTE'|'SISTEMA',texto:string,modo:Modo,respondido:string|null,modelo:string|null,canal:'TEXTO'|'VOZ'='TEXTO'){return (await c.query<{id:string}>(`INSERT INTO asistencia.mensaje_conversacion(id_conversacion,numero_mensaje,tipo_emisor,contenido_mensaje,canal_entrada,ambito_consulta,fecha_mensaje,id_mensaje_respondido,referencia_modelo) VALUES($1::bigint,$2::int,$3::varchar,$4::text,CASE WHEN $3::varchar='USUARIO' THEN $8::varchar ELSE NULL END,$5::varchar,clock_timestamp(),$6::bigint,$7::text) RETURNING id_mensaje::text id`,[id,numero,emisor,texto,modo,respondido,modelo,canal])).rows[0].id;}
 async vincular(c:PoolClient,actor:string,chat:string,mensaje:string,filtros:Criterios,r:Resultado,sello:string){
  // Narrow definer wrapper is needed by the existing source trigger (FOR UPDATE of immutable messages).
  const raiz=(await c.query<{id:string}>(`SELECT asistencia.fn_fuente_consulta_cu31_beta($1::bigint,$2::bigint,$3::bigint,$4::jsonb)::text id`,[actor,chat,mensaje,JSON.stringify({filtros,sello,...(r.total!==undefined?{calculo:r.calculo??'CONTAR'}:{})})])).rows[0].id;
  for(const f of r.fuentes)await c.query(`SELECT asistencia.fn_fuente_registro_cu31_beta($1::bigint,$2::bigint,$3::bigint,$4::bigint,$5::varchar,$6::varchar)`,[actor,chat,mensaje,raiz,f.ambito,f.id]);
 }
 async guardarDocumento(c:PoolClient,actor:string,chat:string,usuario:string,respuesta:string,nombre:string,formato:Formato,bytes:Buffer){
  const a=await this.storage.save(bytes);const mime={PDF:'application/pdf',DOCX:'application/vnd.openxmlformats-officedocument.wordprocessingml.document',XLSX:'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'}[formato];
  return (await c.query<{id:string}>(`SELECT asistencia.fn_adjunto_privado_cu31_beta($1::bigint,$2::bigint,$3::bigint,$4::bigint,$5::text,$6::text,$7::varchar,$8::bigint,$9::varchar)::text id`,[actor,chat,usuario,respuesta,nombre,a.referencia,mime,a.tamano,a.hash])).rows[0].id;
 }
 async originalDocumento(c:PoolClient,actor:string,chat:string,mensaje:string,archivo:string){
  const m=(await c.query<{nombre:string;referencia:string;hash:string;tamano:string}>(`SELECT nombre,referencia,hash,tamano::text FROM asistencia.fn_original_privado_cu31_beta($1::bigint,$2::bigint,$3::bigint,$4::bigint)`,[actor,chat,mensaje,archivo])).rows[0];if(!m||Number(m.tamano)>10_000_000)return null;
  try{return {nombre:m.nombre,bytes:await this.storage.read({referencia:m.referencia,hash:m.hash,tamano:Number(m.tamano)})};}catch{return null;}
 }
 async audit(c:PoolClient,actor:string,accion:string,id:string){const r=await c.query(`INSERT INTO seguridad.auditoria(accion,tipo_recurso,id_recurso,resultado,canal,fecha_hora,id_cuenta_actor,id_funcionalidad) SELECT $1::varchar,'CONVERSACION',$2::text,'EXITOSO','WEB',clock_timestamp(),$3::bigint,id_funcionalidad FROM seguridad.funcionalidad WHERE codigo_funcionalidad='CU31_ASISTENTE_BETA'`,[accion,id,actor]);if(r.rowCount!==1)throw Error('Catálogo CU31 no configurado');}
}
