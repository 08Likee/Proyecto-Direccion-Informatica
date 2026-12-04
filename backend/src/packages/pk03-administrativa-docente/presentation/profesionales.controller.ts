import {Body,Controller,Get,Header,Headers,Param,Post,Query,StreamableFile} from '@nestjs/common';
import {descargaNombre} from '../../pk02-documental-solicitudes/business/archivos.model';
import {ProfesionalesService} from '../business/profesionales.service';
@Controller('profesionales')
export class ProfesionalesController {
 constructor(private readonly service:ProfesionalesService){}
 @Get() @Header('Cache-Control','no-store') listar(@Headers('authorization') a:unknown,@Query() q:unknown){return this.service.listar(a,q);}
 @Post('coincidencias') @Header('Cache-Control','no-store') coincidencias(@Headers('authorization') a:unknown,@Body() b:unknown){return this.service.coincidencias(a,b);}
 @Post() @Header('Cache-Control','no-store') crear(@Headers('authorization') a:unknown,@Body() b:unknown){return this.service.crear(a,b);}
 @Post('alta-digital') @Header('Cache-Control','no-store') digital(@Headers('authorization') a:unknown,@Headers('x-beta-nombre') n:unknown,@Headers('x-beta-datos') d:unknown,@Headers('x-beta-confirmado') k:unknown,@Body() b:unknown){return this.service.crearDigital(a,n,d,k,b);}
 @Get(':id') @Header('Cache-Control','no-store') detalle(@Headers('authorization') a:unknown,@Param('id') id:string){return this.service.detalle(a,id);}
 @Post(':id/rectificar') @Header('Cache-Control','no-store') modificar(@Headers('authorization') a:unknown,@Param('id') id:string,@Body() b:unknown){return this.service.modificar(a,id,b);}
 @Post(':id/archivar') @Header('Cache-Control','no-store') archivar(@Headers('authorization') a:unknown,@Param('id') id:string,@Body() b:unknown){return this.service.archivar(a,id,b);}
 @Get(':id/archivos') @Header('Cache-Control','no-store') archivos(@Headers('authorization') a:unknown,@Param('id') id:string){return this.service.archivos(a,id);}
 @Post(':id/archivos') @Header('Cache-Control','no-store') adjuntar(@Headers('authorization') a:unknown,@Param('id') id:string,@Headers('x-beta-nombre') n:unknown,@Headers('x-beta-funcion') f:unknown,@Headers('x-beta-confirmado') k:unknown,@Body() b:unknown){return this.service.adjuntar(a,id,n,f,k,b);}
 @Post(':id/archivos/fisico') @Header('Cache-Control','no-store') fisico(@Headers('authorization') a:unknown,@Param('id') id:string,@Body() b:unknown){return this.service.adjuntarFisico(a,id,b);}
 @Get(':id/archivos/:archivo') @Header('Cache-Control','no-store') @Header('X-Content-Type-Options','nosniff') async descargar(@Headers('authorization') a:unknown,@Param('id') id:string,@Param('archivo') archivo:string){const doc=await this.service.descargar(a,id,archivo);return new StreamableFile(doc.bytes,{type:'application/octet-stream',disposition:descargaNombre(doc.nombre),length:doc.bytes.length});}
}
