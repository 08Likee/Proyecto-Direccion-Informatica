import { Injectable } from '@nestjs/common';
import type { PoolClient } from 'pg';
import { PrivateFiles } from '../../../infrastructure/storage/private-files';
import { detectarArchivo,REFERENCIA_BETA } from '../business/archivos.model';
import type { ArchivoEntrada } from '../business/archivos.model';
import type { Categoria } from '../business/solicitudes.model';
export type Ambito='correspondencia'|Categoria;
const enlace=(k:Ambito)=>k==='correspondencia'?{table:'administrativo.correspondencia_archivo',id:'id_correspondencia'}:{table:'administrativo.solicitud_estudiantil_archivo',id:'id_solicitud_estudiantil'};
const proyeccion=`a.id_archivo::text id,a.nombre_original nombre,a.tipo_soporte soporte,a.referencia_documento referencia,a.tipo_contenido mime,a.tamano_bytes::text tamano,x.funcion_documento funcion`;
@Injectable()
export class ArchivosRepository {
 private readonly storage=new PrivateFiles();
 async list(c:PoolClient,k:Ambito,id:string){const l=enlace(k);return (await c.query(`SELECT ${proyeccion},(a.tipo_soporte='DIGITAL' AND a.referencia_almacenamiento LIKE 'beta-privado:%') descargable FROM ${l.table} x JOIN administrativo.archivo_documental a USING(id_archivo) WHERE x.${l.id}=$1 AND a.procedencia_archivo='INSTITUCIONAL' ORDER BY a.id_archivo LIMIT 501`,[id])).rows;}
 async insert(c:PoolClient,k:Ambito,id:string,doc:ArchivoEntrada,principal=false){
  const stored=await this.storage.save(doc.bytes);
  const r=await c.query<{id:string}>(`INSERT INTO administrativo.archivo_documental(nombre_original,tipo_soporte,referencia_almacenamiento,tipo_contenido,tamano_bytes,hash_contenido,procedencia_archivo,fecha_registro_archivo) VALUES($1,'DIGITAL',$2,$3,$4,$5,'INSTITUCIONAL',clock_timestamp()) RETURNING id_archivo::text id`,[doc.nombre,stored.referencia,doc.mime,stored.tamano,stored.hash]);
  const archivo=r.rows[0].id;const l=enlace(k);
  if(k==='correspondencia')await c.query(`INSERT INTO administrativo.correspondencia_archivo(${l.id},id_archivo,funcion_documento) VALUES($1,$2,'RESPALDO')`,[id,archivo]);
  else await c.query(`INSERT INTO administrativo.solicitud_estudiantil_archivo(${l.id},id_archivo,funcion_documento,es_sustento_decision) VALUES($1,$2,$3,false)`,[id,archivo,principal?'SOLICITUD':'RESPALDO']);
  return archivo;
 }
 async read(c:PoolClient,k:Ambito,id:string,archivo:string){const l=enlace(k);const r=await c.query<{nombre:string;mime:string;tamano:string;ubicacion:string;hash:string}>(`SELECT a.nombre_original nombre,a.tipo_contenido mime,a.tamano_bytes::text tamano,a.referencia_almacenamiento ubicacion,a.hash_contenido hash FROM ${l.table} x JOIN administrativo.archivo_documental a USING(id_archivo) WHERE x.${l.id}=$1 AND x.id_archivo=$2 AND a.tipo_soporte='DIGITAL' AND a.procedencia_archivo='INSTITUCIONAL'`,[id,archivo]);const a=r.rows[0];if(!a||!REFERENCIA_BETA.test(a.ubicacion))return null;
  const bytes=await this.storage.read({referencia:a.ubicacion,hash:a.hash,tamano:Number(a.tamano)});const valid=detectarArchivo(a.nombre,bytes);if(!valid||valid.mime!==a.mime)throw Error('Integridad documental no verificada');return valid;
 }
 // Solo vínculo al original ya autorizado de otra correspondencia. No copia ni modifica el archivo.
 async reuse(c:PoolClient,origin:string,destination:string,file:string){
  const r=await c.query(`INSERT INTO administrativo.correspondencia_archivo(id_correspondencia,id_archivo,funcion_documento)
   SELECT $2,x.id_archivo,'RESPALDO' FROM administrativo.correspondencia_archivo x JOIN administrativo.archivo_documental a USING(id_archivo)
   WHERE x.id_correspondencia=$1 AND x.id_archivo=$3 AND a.procedencia_archivo='INSTITUCIONAL' AND a.tipo_soporte='DIGITAL'
   AND a.referencia_documento IS NULL AND a.referencia_almacenamiento LIKE 'beta-privado:%'
   AND NOT EXISTS(SELECT 1 FROM administrativo.solicitud_estudiantil_archivo s WHERE s.id_archivo=x.id_archivo)
   AND NOT EXISTS(SELECT 1 FROM transversal.version_publicacion_archivo p WHERE p.id_archivo=x.id_archivo)
   ON CONFLICT (id_correspondencia,id_archivo) DO NOTHING`,[origin,destination,file]);return r.rowCount===1;
 }
 async auditReuse(c:PoolClient,actor:string,origin:string,destination:string,file:string,reason:string){
  const r=await c.query(`INSERT INTO seguridad.auditoria(accion,tipo_recurso,id_recurso,resultado,canal,fecha_hora,id_cuenta_actor,id_funcionalidad,motivo,datos_nuevos)
   SELECT 'REUTILIZAR_ARCHIVO','CORRESPONDENCIA',$1,'EXITOSO','WEB',clock_timestamp(),$2,id_funcionalidad,$3,$4::jsonb FROM seguridad.funcionalidad WHERE codigo_funcionalidad='CU05_CORRESPONDENCIA_BETA'`,[destination,actor,reason,JSON.stringify({idOrigen:origin,idArchivo:file})]);if(r.rowCount!==1)throw Error('Catálogo documental no configurado');
 }
 async audit(c:PoolClient,k:Ambito,actor:string,id:string,accion:string,archivo:string|null){const r=await c.query(`INSERT INTO seguridad.auditoria(accion,tipo_recurso,id_recurso,resultado,canal,fecha_hora,id_cuenta_actor,id_funcionalidad,datos_nuevos) SELECT $1,$2,$3,'EXITOSO','WEB',clock_timestamp(),$4,id_funcionalidad,$6::jsonb FROM seguridad.funcionalidad WHERE codigo_funcionalidad=$5`,[accion,k==='correspondencia'?'CORRESPONDENCIA':'SOLICITUD_ESTUDIANTIL',id,actor,k==='correspondencia'?'CU05_CORRESPONDENCIA_BETA':k==='especial'?'SOL_CASOS_BETA':'SOL_TRAMITES_BETA',archivo?JSON.stringify({idArchivo:archivo}):null]);if(r.rowCount!==1)throw Error('Catálogo documental no configurado');}
}
