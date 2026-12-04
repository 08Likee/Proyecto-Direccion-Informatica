import { Injectable } from '@nestjs/common';
import type { PoolClient } from 'pg';
import { PrivateFiles } from '../../../infrastructure/storage/private-files';
import { detectarArchivo, REFERENCIA_BETA } from '../../pk02-documental-solicitudes/business/archivos.model';
import type { ArchivoEntrada } from '../../pk02-documental-solicitudes/business/archivos.model';
import type { DatosDocentes, EstadoDocente, FiltrosDocentes, IdentidadNueva } from '../business/docentes.model';

// Persistencia de consulta CU-11. Aún no expuesta a HTTP: el servicio deberá
// autorizar por ámbito y registrar auditoría antes de devolver datos al cliente.
const estado = `CASE WHEN r.naturaleza_registro='COBERTURA' THEN 'SIN_DECISION_INDIVIDUAL' ELSE coalesce(d.resultado_decision::text,'PENDIENTE') END`;
const campos = `r.id_registro_docente::text id,r.naturaleza_registro naturaleza,r.tipo_actuacion tipo,
 r.nombre_docente_documentado nombre,r.referencia_cobertura cobertura,r.fecha_referencia::text fecha,
 r.modalidad_academica modalidad,r.id_periodo_academico::text periodo,r.id_profesional_referencia::text profesional,${estado} estado`;
const origen = `administrativo.registro_docente r LEFT JOIN administrativo.decision_docente d USING(id_registro_docente)`;
export type RegistroDocente = DatosDocentes & {id:string;estado:EstadoDocente};
export type DetalleDocente = RegistroDocente & {fechaDecision:string|null;fundamento:string|null;decisor:string|null};
export type ArchivoDocente = {id:string;nombre:string;referencia:string|null;soporte:string;funcion:string;sustento:boolean;mime:string|null;tamano:string|null;descargable:boolean};
@Injectable()
export class DocentesRepository {
  private readonly storage = new PrivateFiles();
  async periodos(c:PoolClient) {
    return (await c.query<{id:string;gestion:number;nombre:string;tipo:string}>(`SELECT id_periodo_academico::text id,gestion,identificacion_periodo nombre,tipo_periodo tipo FROM academico.periodo_academico ORDER BY gestion DESC,identificacion_periodo,id_periodo_academico LIMIT 1001`)).rows;
  }
  async periodoExiste(c:PoolClient,id:string) {
    return (await c.query('SELECT 1 FROM academico.periodo_academico WHERE id_periodo_academico=$1::bigint',[id])).rowCount===1;
  }
  async listar(c:PoolClient,f:FiltrosDocentes) {
    const {rows}=await c.query<RegistroDocente>(`SELECT ${campos} FROM ${origen}
      WHERE ($1::text IS NULL OR r.tipo_actuacion::text=$1::text)
      AND ($2::text IS NULL OR r.naturaleza_registro::text=$2::text)
      AND ($3::text IS NULL OR strpos(lower(coalesce(r.nombre_docente_documentado,'')),lower($3::text))>0)
      AND ($4::bigint IS NULL OR r.id_periodo_academico=$4::bigint)
      AND ($5::text IS NULL OR r.modalidad_academica::text=$5::text)
      AND ($6::text IS NULL OR ${estado}=$6::text)
      ORDER BY r.fecha_referencia DESC,r.id_registro_docente DESC LIMIT 26 OFFSET $7::integer`,
      [f.tipo,f.naturaleza,f.q,f.periodo,f.modalidad,f.estado,(f.pagina-1)*25]);
    return {registros:rows.slice(0,25),pagina:f.pagina,haySiguiente:rows.length>25&&f.pagina<500};
  }
  async detalle(c:PoolClient,id:string) {
    return (await c.query<DetalleDocente>(`SELECT ${campos},d.fecha_decision::text "fechaDecision",d.fundamento_decision fundamento,d.id_cuenta_decisor::text decisor FROM ${origen} WHERE r.id_registro_docente=$1::bigint`,[id])).rows[0];
  }
  // No utilizar desde un permiso de consulta general: requiere permiso documental independiente.
  async archivos(c:PoolClient,id:string) {
    return (await c.query<ArchivoDocente>(`SELECT a.id_archivo::text id,a.nombre_original nombre,a.referencia_documento referencia,a.tipo_soporte soporte,
      x.funcion_documento funcion,x.es_sustento_decision sustento,a.tipo_contenido mime,a.tamano_bytes::text tamano,
      (a.tipo_soporte='DIGITAL' AND a.referencia_almacenamiento LIKE 'beta-privado:%') descargable
      FROM administrativo.registro_docente_archivo x JOIN administrativo.archivo_documental a USING(id_archivo)
      WHERE x.id_registro_docente=$1::bigint AND a.procedencia_archivo='INSTITUCIONAL' ORDER BY a.id_archivo LIMIT 501`,[id])).rows;
  }
  async identidades(c:PoolClient,q:string){
    return (await c.query<{id:string;nombre:string;registro:string|null;cedula:string|null}>(`SELECT id_profesional_referencia::text id,nombre_completo nombre,registro_docente registro,cedula_identidad cedula FROM administrativo.profesional_referencia WHERE strpos(lower(concat_ws(' ',nombre_completo,registro_docente,cedula_identidad)),lower($1::text))>0 ORDER BY nombre_completo,id_profesional_referencia LIMIT 51`,[q])).rows;
  }
  async identidad(c:PoolClient,id:string){return (await c.query<{nombre:string}>(`SELECT nombre_completo nombre FROM administrativo.profesional_referencia WHERE id_profesional_referencia=$1::bigint`,[id])).rows[0];}
  async coincidenciasIdentidad(c:PoolClient,nombre:string,n:IdentidadNueva){return (await c.query<{id:string;nombre:string;registro:string|null;cedula:string|null;identidad:boolean}>(`SELECT id_profesional_referencia::text id,nombre_completo nombre,registro_docente registro,cedula_identidad cedula,coalesce((lower(btrim(registro_docente))=lower($2::text) OR lower(btrim(cedula_identidad))=lower($3::text)),false) identidad FROM administrativo.profesional_referencia WHERE lower(btrim(nombre_completo))=lower($1::text) OR lower(btrim(registro_docente))=lower($2::text) OR lower(btrim(cedula_identidad))=lower($3::text) ORDER BY id_profesional_referencia LIMIT 21`,[nombre,n.registro,n.cedula])).rows;}
  async crearIdentidad(c:PoolClient,nombre:string,n:IdentidadNueva){return (await c.query<{id:string}>(`INSERT INTO administrativo.profesional_referencia(nombre_completo,registro_docente,cedula_identidad) VALUES($1::text,$2::varchar,$3::varchar) RETURNING id_profesional_referencia::text id`,[nombre,n.registro,n.cedula])).rows[0].id;}
  async coincidencias(c:PoolClient,d:DatosDocentes,excluir:string|null){return (await c.query<RegistroDocente>(`SELECT ${campos} FROM ${origen} WHERE r.naturaleza_registro=$1::varchar AND r.tipo_actuacion=$2::varchar AND r.id_periodo_academico IS NOT DISTINCT FROM $3::bigint AND ($4::bigint IS NULL OR r.id_registro_docente<>$4::bigint) AND (($5::bigint IS NOT NULL AND r.id_profesional_referencia=$5::bigint) OR ($6::text IS NOT NULL AND lower(btrim(r.nombre_docente_documentado))=lower($6::text)) OR ($7::text IS NOT NULL AND lower(btrim(r.referencia_cobertura))=lower($7::text))) ORDER BY r.id_registro_docente LIMIT 21`,[d.naturaleza,d.tipo,d.periodo,excluir,d.profesional,d.nombre,d.cobertura])).rows;}
  async crear(c:PoolClient,d:DatosDocentes){return (await c.query<{id:string}>(`INSERT INTO administrativo.registro_docente(naturaleza_registro,tipo_actuacion,nombre_docente_documentado,referencia_cobertura,fecha_referencia,modalidad_academica,id_periodo_academico,id_profesional_referencia) VALUES($1::varchar,$2::varchar,$3::text,$4::text,$5::date,$6::varchar,$7::bigint,$8::bigint) RETURNING id_registro_docente::text id`,[d.naturaleza,d.tipo,d.nombre,d.cobertura,d.fecha,d.modalidad,d.periodo,d.profesional])).rows[0].id;}
  async corregir(c:PoolClient,id:string,d:DatosDocentes){await c.query(`UPDATE administrativo.registro_docente SET naturaleza_registro=$2::varchar,tipo_actuacion=$3::varchar,nombre_docente_documentado=$4::text,referencia_cobertura=$5::text,fecha_referencia=$6::date,modalidad_academica=$7::varchar,id_periodo_academico=$8::bigint,id_profesional_referencia=$9::bigint WHERE id_registro_docente=$1::bigint`,[id,d.naturaleza,d.tipo,d.nombre,d.cobertura,d.fecha,d.modalidad,d.periodo,d.profesional]);}
  async adjuntar(c:PoolClient,id:string,funcion:string,doc:ArchivoEntrada|{nombre:string;referencia:string}){
    let archivo:string;
    if('bytes' in doc){const a=await this.storage.save(doc.bytes);archivo=(await c.query<{id:string}>(`INSERT INTO administrativo.archivo_documental(nombre_original,tipo_soporte,referencia_almacenamiento,tipo_contenido,tamano_bytes,hash_contenido,procedencia_archivo,fecha_registro_archivo) VALUES($1::text,'DIGITAL',$2::text,$3::varchar,$4::bigint,$5::varchar,'INSTITUCIONAL',clock_timestamp()) RETURNING id_archivo::text id`,[doc.nombre,a.referencia,doc.mime,a.tamano,a.hash])).rows[0].id;}
    else archivo=(await c.query<{id:string}>(`INSERT INTO administrativo.archivo_documental(nombre_original,tipo_soporte,referencia_documento,procedencia_archivo,fecha_registro_archivo) VALUES($1::text,'FISICO',$2::text,'INSTITUCIONAL',clock_timestamp()) RETURNING id_archivo::text id`,[doc.nombre,doc.referencia])).rows[0].id;
    await c.query(`INSERT INTO administrativo.registro_docente_archivo(id_registro_docente,id_archivo,funcion_documento,es_sustento_decision) VALUES($1::bigint,$2::bigint,$3::varchar,false)`,[id,archivo,funcion]);return archivo;
  }
  async original(c:PoolClient,id:string,archivo:string){const a=(await c.query<{nombre:string;mime:string;tamano:string;ubicacion:string;hash:string}>(`SELECT a.nombre_original nombre,a.tipo_contenido mime,a.tamano_bytes::text tamano,a.referencia_almacenamiento ubicacion,a.hash_contenido hash FROM administrativo.registro_docente_archivo x JOIN administrativo.archivo_documental a USING(id_archivo) WHERE x.id_registro_docente=$1::bigint AND x.id_archivo=$2::bigint AND a.tipo_soporte='DIGITAL' AND a.procedencia_archivo='INSTITUCIONAL'`,[id,archivo])).rows[0];if(!a||!REFERENCIA_BETA.test(a.ubicacion))return null;const bytes=await this.storage.read({referencia:a.ubicacion,hash:a.hash,tamano:Number(a.tamano)});const doc=detectarArchivo(a.nombre,bytes);if(!doc||doc.mime!==a.mime)throw Error('Original no íntegro');return doc;}
  async director(c:PoolClient,actor:string){return (await c.query(`SELECT 1 FROM seguridad.asignacion_rol a JOIN seguridad.rol r USING(id_rol) WHERE a.id_cuenta=$1::bigint AND r.codigo_rol='DIRECTOR' AND r.estado_rol='ACTIVO' AND a.fecha_inicio<=clock_timestamp() AND a.fecha_fin IS NULL`,[actor])).rowCount===1;}
  async decidir(c:PoolClient,id:string,archivo:string,actor:string,v:{resultado:string;fundamento:string;fecha:string;referenciaRequisitos:string|null}){
    const marcado=await c.query(`UPDATE administrativo.registro_docente_archivo SET es_sustento_decision=true WHERE id_registro_docente=$1::bigint AND id_archivo=$2::bigint`,[id,archivo]);if(marcado.rowCount!==1)throw Error('Sustento no disponible');
    await c.query(`INSERT INTO administrativo.decision_docente(id_registro_docente,resultado_decision,fecha_decision,fundamento_decision,id_cuenta_decisor) VALUES($1::bigint,$2::varchar,$3::date,$4::text,$5::bigint)`,[id,v.resultado,v.fecha,v.referenciaRequisitos?`${v.fundamento}\nReferencia de requisitos revisada manualmente: ${v.referenciaRequisitos}`:v.fundamento,actor]);
  }
  async candidatos(c:PoolClient,id:string){return (await c.query(`SELECT p.id_perfil_profesional::text id,r.nombre_completo nombre,p.especialidad,p.estado_perfil estado FROM administrativo.registro_docente_perfil x JOIN administrativo.perfil_profesional p USING(id_perfil_profesional) JOIN administrativo.profesional_referencia r ON r.id_profesional_referencia=p.id_perfil_profesional WHERE x.id_registro_docente=$1::bigint ORDER BY r.nombre_completo,p.id_perfil_profesional LIMIT 501`,[id])).rows;}
  async candidato(c:PoolClient,id:string,perfil:string){const result=await c.query(`INSERT INTO administrativo.registro_docente_perfil(id_registro_docente,id_perfil_profesional) SELECT $1::bigint,p.id_perfil_profesional FROM administrativo.perfil_profesional p WHERE p.id_perfil_profesional=$2::bigint AND p.estado_perfil='VIGENTE' ON CONFLICT DO NOTHING`,[id,perfil]);return result.rowCount===1;}
  async candidatoExiste(c:PoolClient,id:string,perfil:string){return (await c.query(`SELECT 1 FROM administrativo.registro_docente_perfil x JOIN administrativo.perfil_profesional p USING(id_perfil_profesional) WHERE x.id_registro_docente=$1::bigint AND x.id_perfil_profesional=$2::bigint AND p.estado_perfil='VIGENTE'`,[id,perfil])).rowCount===1;}
  async cvExiste(c:PoolClient,perfil:string,cv:string){return (await c.query(`SELECT 1 FROM administrativo.perfil_profesional_archivo x JOIN administrativo.archivo_documental a USING(id_archivo) WHERE x.id_perfil_profesional=$1::bigint AND x.id_archivo=$2::bigint AND x.funcion_documento='CV' AND x.numero_version_cv IS NOT NULL AND a.procedencia_archivo='INSTITUCIONAL'`,[perfil,cv])).rowCount===1;}
  async invitaciones(c:PoolClient,id:string){return (await c.query(`SELECT i.id_invitacion::text id,i.fecha_invitacion::text fecha,i.contexto_invitacion contexto,i.referencia_invitacion referencia,i.resultado_invitacion resultado,i.id_perfil_profesional::text perfil,r.nombre_completo nombre,i.id_archivo_cv_considerado::text cv,x.numero_version_cv version,i.id_archivo_evidencia::text evidencia FROM administrativo.invitacion_profesional i JOIN administrativo.profesional_referencia r ON r.id_profesional_referencia=i.id_perfil_profesional JOIN administrativo.perfil_profesional_archivo x ON (x.id_perfil_profesional,x.id_archivo)=(i.id_perfil_profesional,i.id_archivo_cv_considerado) WHERE i.id_registro_docente=$1::bigint ORDER BY i.id_invitacion DESC LIMIT 501`,[id])).rows;}
  async coincidenciasInvitacion(c:PoolClient,referencia:string){return (await c.query<{id:string}>(`SELECT id_invitacion::text id FROM administrativo.invitacion_profesional WHERE lower(btrim(referencia_invitacion))=lower($1::text) ORDER BY id_invitacion LIMIT 21`,[referencia])).rows;}
  async invitacion(c:PoolClient,id:string,registro:string){return (await c.query<{id:string;resultado:string|null}>(`SELECT id_invitacion::text id,resultado_invitacion resultado FROM administrativo.invitacion_profesional WHERE id_invitacion=$1::bigint AND id_registro_docente=$2::bigint`,[id,registro])).rows[0];}
  async crearInvitacion(c:PoolClient,v:{registro:string;perfil:string;cv:string;fecha:string;contexto:string;referencia:string;resultado:string|null;evidencia:string|null}){return (await c.query<{id:string}>(`INSERT INTO administrativo.invitacion_profesional(fecha_invitacion,contexto_invitacion,referencia_invitacion,resultado_invitacion,id_registro_docente,id_perfil_profesional,id_archivo_cv_considerado,id_archivo_evidencia) VALUES($1::date,$2::text,$3::text,$4::varchar,$5::bigint,$6::bigint,$7::bigint,$8::bigint) RETURNING id_invitacion::text id`,[v.fecha,v.contexto,v.referencia,v.resultado,v.registro,v.perfil,v.cv,v.evidencia])).rows[0].id;}
  async resultadoInvitacion(c:PoolClient,id:string,resultado:string){await c.query(`UPDATE administrativo.invitacion_profesional SET resultado_invitacion=$2::varchar WHERE id_invitacion=$1::bigint`,[id,resultado]);}
  async historia(c:PoolClient,id:string){return (await c.query(`SELECT * FROM seguridad.fn_historia_docente_beta($1::bigint)`,[id])).rows;}
  async audit(c:PoolClient,actor:string,accion:string,id:string|null,antes:unknown=null,despues:unknown=null,motivo:string|null=null){const r=await c.query(`INSERT INTO seguridad.auditoria(accion,tipo_recurso,id_recurso,resultado,canal,fecha_hora,id_cuenta_actor,id_funcionalidad,datos_anteriores,datos_nuevos,motivo) SELECT $1::varchar,CASE WHEN $2::text IS NULL THEN NULL ELSE 'REGISTRO_DOCENTE' END,$2::text,'EXITOSO','WEB',clock_timestamp(),$3::bigint,id_funcionalidad,$4::jsonb,$5::jsonb,$6::text FROM seguridad.funcionalidad WHERE codigo_funcionalidad='CU11_12_DOCENTES_BETA'`,[accion,id,actor,antes===null?null:JSON.stringify(antes),despues===null?null:JSON.stringify(despues),motivo]);if(r.rowCount!==1)throw Error('Catálogo CU11/12 no configurado');}
}
