import { Injectable, BadRequestException, NotFoundException } from '@nestjs/common';
import { PublicacionesRepository } from '../data/publicaciones.repository';
import { idValido, categoriaValida, paginaValida } from './publicaciones.model';
@Injectable()
export class PublicacionesService {
  constructor(private readonly repo: PublicacionesRepository) {}
  listar(tipo: unknown, pagina: unknown) {
    if (tipo !== undefined && (typeof tipo !== 'string' || !categoriaValida(tipo))) throw new BadRequestException('Categoría no admitida');
    if (typeof pagina !== 'string' || !paginaValida(pagina)) throw new BadRequestException('Página no válida');
    return this.repo.listar(typeof tipo === 'string' ? tipo : null, Number(pagina));
  }
  async consultar(id: string) {
    if (!idValido(id)) throw new NotFoundException('Publicación no disponible');
    const result = await this.repo.consultar(id);
    if (!result) throw new NotFoundException('Publicación no disponible');
    return result;
  }
}
