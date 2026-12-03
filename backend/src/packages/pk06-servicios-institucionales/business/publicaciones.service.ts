import { Injectable, BadRequestException, NotFoundException, ServiceUnavailableException } from '@nestjs/common';
import { PublicacionesRepository } from '../data/publicaciones.repository';
import { idValido, categoriaValida, paginaValida } from './publicaciones.model';
import {PrivateFiles} from '../../../infrastructure/storage/private-files';
import {detectarArchivo,REFERENCIA_BETA} from '../../pk02-documental-solicitudes/business/archivos.model';
@Injectable()
export class PublicacionesService {
  private readonly storage=new PrivateFiles();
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
  async adjunto(id:string,archivo:string){
    if(!idValido(id)||!idValido(archivo))throw new NotFoundException('Adjunto no disponible');
    const a=await this.repo.adjunto(id,archivo);if(!a||!REFERENCIA_BETA.test(a.ubicacion))throw new NotFoundException('Adjunto no disponible');
    const bytes=await this.storage.read({referencia:a.ubicacion,hash:a.hash,tamano:Number(a.tamano)}).catch(()=>{throw new ServiceUnavailableException('Adjunto temporalmente no disponible');});
    const valid=detectarArchivo(a.nombre,bytes);if(!valid||valid.mime!==a.mime)throw new ServiceUnavailableException('Adjunto temporalmente no disponible');
    // Revalidate public visibility after reading the original, immediately before returning bytes.
    const vigente=await this.repo.adjunto(id,archivo);if(!vigente||vigente.hash!==a.hash||vigente.ubicacion!==a.ubicacion)throw new NotFoundException('Adjunto no disponible');
    return valid;
  }

}
