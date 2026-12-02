import { Injectable } from '@nestjs/common';
import { DatabaseService } from '../../../infrastructure/database/database.service';
import { PublicacionPublica } from '../business/publicaciones.model';
const campos = `id_version_publicacion::text AS id, tipo_publicacion AS tipo, titulo, contenido, fecha_publicacion AS "fechaPublicacion"`;
@Injectable()
export class PublicacionesRepository {
  constructor(private readonly db: DatabaseService) {}
  listar(tipo: string | null, pagina: number) {
    return this.db.query<PublicacionPublica>(`SELECT ${campos} FROM transversal.vw_publicacion_vigente WHERE ($1::text IS NULL OR tipo_publicacion = $1) ORDER BY fecha_publicacion DESC, id_version_publicacion DESC LIMIT 12 OFFSET $2`, [tipo, (pagina - 1) * 12]);
  }
  async consultar(id: string) {
    return (await this.db.query<PublicacionPublica>(`SELECT ${campos} FROM transversal.vw_publicacion_vigente WHERE id_version_publicacion = $1::bigint`, [id]))[0];
  }
}
