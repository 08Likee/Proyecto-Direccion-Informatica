import { Controller, Get, Header, Param, Query } from '@nestjs/common';
import { PublicacionesService } from '../business/publicaciones.service';
@Controller('publicaciones')
export class PublicacionesController {
  constructor(private readonly service: PublicacionesService) {}
  @Get() @Header('Cache-Control', 'no-store')
  listar(@Query('tipo') tipo: unknown, @Query('pagina') pagina: unknown = '1') { return this.service.listar(tipo, pagina); }
  @Get(':id') @Header('Cache-Control', 'no-store')
  consultar(@Param('id') id: string) { return this.service.consultar(id); }
}
