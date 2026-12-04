import {Body,Controller,Get,Header,Headers,Param,Post,Query,StreamableFile} from '@nestjs/common';
import {descargaNombre} from '../../pk02-documental-solicitudes/business/archivos.model';
import {EventosService} from '../business/eventos.service';
@Controller('eventos')
export class EventosController{
 constructor(private readonly s:EventosService){}
 @Get() @Header('Cache-Control','no-store') listar(@Headers('authorization') a:unknown,@Query() q:unknown){return this.s.eventos(a,q);}
 @Post('coincidencias') @Header('Cache-Control','no-store') coincidencias(@Headers('authorization') a:unknown,@Body() b:unknown){return this.s.coincidencias(a,b);}
 @Post() @Header('Cache-Control','no-store') crear(@Headers('authorization') a:unknown,@Body() b:unknown){return this.s.crearEvento(a,b);}
 @Post('alta-digital') @Header('Cache-Control','no-store') digital(@Headers('authorization') a:unknown,@Headers('x-beta-nombre') n:unknown,@Headers('x-beta-datos') d:unknown,@Headers('x-beta-confirmado') k:unknown,@Body() b:unknown){return this.s.digital(a,'evento',n,d,k,b);}
 @Get(':id') @Header('Cache-Control','no-store') detalle(@Headers('authorization') a:unknown,@Param('id') id:string){return this.s.detalle(a,'evento',id);}
 @Post(':id/realizacion') @Header('Cache-Control','no-store') realizacion(@Headers('authorization') a:unknown,@Param('id') id:string,@Body() b:unknown){return this.s.realizacion(a,id,b);}
 @Post(':id/realizacion/digital') @Header('Cache-Control','no-store') realizacionDigital(@Headers('authorization') a:unknown,@Param('id') id:string,@Headers('x-beta-nombre') n:unknown,@Headers('x-beta-datos') d:unknown,@Headers('x-beta-confirmado') k:unknown,@Body() b:unknown){return this.s.digital(a,'evento',n,d,k,b,id);}
 @Get(':id/archivos') @Header('Cache-Control','no-store') archivos(@Headers('authorization') a:unknown,@Param('id') id:string){return this.s.archivos(a,'evento',id);}
 @Get(':id/archivos/:archivo') @Header('Cache-Control','no-store') @Header('X-Content-Type-Options','nosniff') async descarga(@Headers('authorization') a:unknown,@Param('id') id:string,@Param('archivo') f:string){const doc=await this.s.descargar(a,'evento',id,f);return new StreamableFile(doc.bytes,{type:'application/octet-stream',disposition:descargaNombre(doc.nombre),length:doc.bytes.length});}
}
@Controller('ambientes')
export class AmbientesController{
 constructor(private readonly s:EventosService){}
 @Get() @Header('Cache-Control','no-store') ambientes(@Headers('authorization') a:unknown){return this.s.ambientes(a);}
 @Get('disponibilidad') @Header('Cache-Control','no-store') disponibilidad(@Headers('authorization') a:unknown,@Query() q:unknown){return this.s.disponibilidad(a,q);}
 @Get('solicitudes') @Header('Cache-Control','no-store') listar(@Headers('authorization') a:unknown,@Query() q:unknown){return this.s.solicitudes(a,q);}
 @Post('solicitudes') @Header('Cache-Control','no-store') crear(@Headers('authorization') a:unknown,@Body() b:unknown){return this.s.crearSolicitud(a,b);}
 @Post('solicitudes/alta-digital') @Header('Cache-Control','no-store') digital(@Headers('authorization') a:unknown,@Headers('x-beta-nombre') n:unknown,@Headers('x-beta-datos') d:unknown,@Headers('x-beta-confirmado') k:unknown,@Body() b:unknown){return this.s.digital(a,'solicitud',n,d,k,b);}
 @Get('solicitudes/:id') @Header('Cache-Control','no-store') detalle(@Headers('authorization') a:unknown,@Param('id') id:string){return this.s.detalle(a,'solicitud',id);}
 @Post('solicitudes/:id/decision') @Header('Cache-Control','no-store') resolver(@Headers('authorization') a:unknown,@Param('id') id:string,@Body() b:unknown){return this.s.resolver(a,id,b);}
 @Get('solicitudes/:id/archivos') @Header('Cache-Control','no-store') archivos(@Headers('authorization') a:unknown,@Param('id') id:string){return this.s.archivos(a,'solicitud',id);}
 @Get('solicitudes/:id/archivos/:archivo') @Header('Cache-Control','no-store') @Header('X-Content-Type-Options','nosniff') async descarga(@Headers('authorization') a:unknown,@Param('id') id:string,@Param('archivo') f:string){const doc=await this.s.descargar(a,'solicitud',id,f);return new StreamableFile(doc.bytes,{type:'application/octet-stream',disposition:descargaNombre(doc.nombre),length:doc.bytes.length});}
}
