import {Body,Controller,Get,Header,Headers,Param,Post,Query,StreamableFile} from '@nestjs/common';
import {descargaNombre} from '../../pk02-documental-solicitudes/business/archivos.model';
import {ImportacionService} from '../business/importacion.service';
@Controller('importaciones')
export class ImportacionController{
 constructor(private readonly s:ImportacionService){}
 @Get('catalogo') @Header('Cache-Control','no-store') catalogo(@Headers('authorization') a:unknown){return this.s.catalogo(a);}
 @Get() @Header('Cache-Control','no-store') listar(@Headers('authorization') a:unknown,@Query() q:unknown){return this.s.listar(a,q);}
 @Post('cargar') @Header('Cache-Control','no-store') cargar(@Headers('authorization') a:unknown,@Headers('x-beta-nombre') n:unknown,@Headers('x-beta-destino') d:unknown,@Headers('x-beta-confirmado') ok:unknown,@Body() b:unknown){return this.s.cargar(a,n,d,ok,b);}
 @Get(':id') @Header('Cache-Control','no-store') detalle(@Headers('authorization') a:unknown,@Param('id') id:string){return this.s.detalle(a,id);}
 @Get(':id/fuente') @Header('Cache-Control','no-store') @Header('X-Content-Type-Options','nosniff') async fuente(@Headers('authorization') a:unknown,@Param('id') id:string){const d=await this.s.descargar(a,id);return new StreamableFile(d.bytes,{type:'application/octet-stream',disposition:descargaNombre(d.nombre),length:d.bytes.length});}
 @Post(':id/unidades/:unidad/mapear') @Header('Cache-Control','no-store') mapear(@Headers('authorization') a:unknown,@Param('id') id:string,@Param('unidad') u:string,@Body() b:unknown){return this.s.mapear(a,id,u,b);}
 @Post(':id/unidades/:unidad/revisar') @Header('Cache-Control','no-store') revisar(@Headers('authorization') a:unknown,@Param('id') id:string,@Param('unidad') u:string,@Body() b:unknown){return this.s.revisar(a,id,u,b);}
 @Post(':id/unidades/:unidad/propuesta') @Header('Cache-Control','no-store') proponer(@Headers('authorization') a:unknown,@Param('id') id:string,@Param('unidad') u:string,@Body() b:unknown){return this.s.proponer(a,id,u,b);}
 @Post(':id/confirmar') @Header('Cache-Control','no-store') confirmar(@Headers('authorization') a:unknown,@Param('id') id:string,@Body() b:unknown){return this.s.confirmar(a,id,b);}
 @Post(':id/cancelar') @Header('Cache-Control','no-store') cancelar(@Headers('authorization') a:unknown,@Param('id') id:string,@Body() b:unknown){return this.s.cancelar(a,id,b);}
}
