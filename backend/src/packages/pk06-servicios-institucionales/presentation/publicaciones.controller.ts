import { Controller, Get, Header, Param, Query, StreamableFile } from '@nestjs/common';
import {descargaNombre} from '../../pk02-documental-solicitudes/business/archivos.model';
import { PublicacionesService } from '../business/publicaciones.service';
@Controller('publicaciones')
export class PublicacionesController {
  constructor(private readonly service: PublicacionesService) {}
  @Get() @Header('Cache-Control', 'no-store')
  listar(@Query('tipo') tipo: unknown, @Query('pagina') pagina: unknown = '1') { return this.service.listar(tipo, pagina); }
  @Get(':id') @Header('Cache-Control', 'no-store')
  consultar(@Param('id') id: string) { return this.service.consultar(id); }
  @Get(':id/adjuntos/:archivo') @Header('Cache-Control','no-store') @Header('X-Content-Type-Options','nosniff')
  async adjunto(@Param('id') id:string,@Param('archivo') archivo:string){const doc=await this.service.adjunto(id,archivo);return new StreamableFile(doc.bytes,{type:'application/octet-stream',disposition:descargaNombre(doc.nombre),length:doc.bytes.length});}

}
