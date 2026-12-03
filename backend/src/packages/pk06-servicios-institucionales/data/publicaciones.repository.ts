import { Injectable } from '@nestjs/common';
import { DatabaseService } from '../../../infrastructure/database/database.service';
import { PublicacionPublica } from '../business/publicaciones.model';
const campos = `id_version_publicacion::text AS id, tipo_publicacion AS tipo, titulo, contenido, fecha_publicacion AS "fechaPublicacion"`;
@Injectable()
export class PublicacionesRepository {
  constructor(private readonly db: DatabaseService) {}
  listar(tipo: string | null, pagina: number) {
    return this.db.query<PublicacionPublica>(`SELECT ${campos}, (SELECT jsonb_build_object('id',a.id_archivo::text,'nombre',a.nombre_original,'tamano',a.tamano_bytes::text,'mime',a.tipo_contenido) FROM transversal.vw_adjuntos_publicos_beta a WHERE a.id_version_publicacion=v.id_version_publicacion AND a.tipo_contenido IN ('image/png','image/jpeg') ORDER BY a.orden_archivo,a.id_archivo LIMIT 1) portada FROM transversal.vw_publicacion_vigente v WHERE ($1::text IS NULL OR tipo_publicacion = $1) ORDER BY fecha_publicacion DESC, id_version_publicacion DESC LIMIT 12 OFFSET $2`, [tipo, (pagina - 1) * 12]);
  }
  async consultar(id: string) {
    // A single statement gives the public metadata and attachment list one MVCC snapshot.
    return (await this.db.query<PublicacionPublica>(`SELECT ${campos}, COALESCE((SELECT jsonb_agg(jsonb_build_object('id',a.id_archivo::text,'nombre',a.nombre_original,'tamano',a.tamano_bytes::text,'mime',a.tipo_contenido) ORDER BY a.orden_archivo,a.id_archivo) FROM (SELECT id_archivo,nombre_original,tamano_bytes,tipo_contenido,orden_archivo FROM transversal.vw_adjuntos_publicos_beta WHERE id_version_publicacion=$1::bigint ORDER BY orden_archivo,id_archivo LIMIT 5) a),'[]'::jsonb) adjuntos FROM transversal.vw_publicacion_vigente WHERE id_version_publicacion = $1::bigint`, [id]))[0];
  }
  async adjunto(id:string,archivo:string){return (await this.db.query<{nombre:string;mime:string;tamano:string;ubicacion:string;hash:string}>(`SELECT nombre_original nombre,tipo_contenido mime,tamano_bytes::text tamano,referencia_almacenamiento ubicacion,hash_contenido hash FROM transversal.vw_adjuntos_publicos_beta WHERE id_version_publicacion=$1 AND id_archivo=$2`,[id,archivo]))[0];}

}
