import {Body,Controller,Get,Header,Headers,Param,Post,Query,StreamableFile} from '@nestjs/common';
import {descargaNombre} from '../../pk02-documental-solicitudes/business/archivos.model';
import {DocentesService} from '../business/docentes.service';
@Controller('docentes')
export class DocentesController {
 constructor(private readonly service:DocentesService){}
 @Get() @Header('Cache-Control','no-store') listar(@Headers('authorization') a:unknown,@Query() q:unknown){return this.service.listar(a,q);}
 @Get('periodos') @Header('Cache-Control','no-store') periodos(@Headers('authorization') a:unknown){return this.service.periodos(a);}
 @Get('identidades') @Header('Cache-Control','no-store') identidades(@Headers('authorization') a:unknown,@Query('q') q:unknown){return this.service.identidades(a,q);}
 @Post('coincidencias') @Header('Cache-Control','no-store') coincidencias(@Headers('authorization') a:unknown,@Body() b:unknown){return this.service.coincidencias(a,b);}
 @Post() @Header('Cache-Control','no-store') crear(@Headers('authorization') a:unknown,@Body() b:unknown){return this.service.crear(a,b);}
 @Post('alta-digital') @Header('Cache-Control','no-store') crearDigital(@Headers('authorization') a:unknown,@Headers('x-beta-nombre') n:unknown,@Headers('x-beta-datos') d:unknown,@Headers('x-beta-confirmado') k:unknown,@Body() b:unknown){return this.service.crearDigital(a,n,d,k,b);}
 @Get(':id') @Header('Cache-Control','no-store') detalle(@Headers('authorization') a:unknown,@Param('id') id:string){return this.service.detalle(a,id);}
 @Post(':id/rectificar') @Header('Cache-Control','no-store') corregir(@Headers('authorization') a:unknown,@Param('id') id:string,@Body() b:unknown){return this.service.corregir(a,id,b);}
 @Get(':id/archivos') @Header('Cache-Control','no-store') archivos(@Headers('authorization') a:unknown,@Param('id') id:string){return this.service.archivos(a,id);}
 @Post(':id/archivos') @Header('Cache-Control','no-store') digital(@Headers('authorization') a:unknown,@Param('id') id:string,@Headers('x-beta-nombre') n:unknown,@Headers('x-beta-funcion') f:unknown,@Headers('x-beta-version') v:unknown,@Headers('x-beta-confirmado') k:unknown,@Body() b:unknown){return this.service.adjuntarDigital(a,id,n,f,v,k,b);}
 @Post(':id/archivos/fisico') @Header('Cache-Control','no-store') fisico(@Headers('authorization') a:unknown,@Param('id') id:string,@Body() b:unknown){return this.service.adjuntarFisico(a,id,b);}
 @Get(':id/archivos/:archivo') @Header('Cache-Control','no-store') @Header('X-Content-Type-Options','nosniff') async descargar(@Headers('authorization') a:unknown,@Param('id') id:string,@Param('archivo') archivo:string){const doc=await this.service.descargar(a,id,archivo);return new StreamableFile(doc.bytes,{type:'application/octet-stream',disposition:descargaNombre(doc.nombre),length:doc.bytes.length});}
 @Post(':id/decision') @Header('Cache-Control','no-store') resolver(@Headers('authorization') a:unknown,@Param('id') id:string,@Body() b:unknown){return this.service.resolver(a,id,b);}
 @Get(':id/candidatos') @Header('Cache-Control','no-store') candidatos(@Headers('authorization') a:unknown,@Param('id') id:string){return this.service.candidatos(a,id);}
 @Post(':id/candidatos') @Header('Cache-Control','no-store') vincular(@Headers('authorization') a:unknown,@Param('id') id:string,@Body() b:unknown){return this.service.vincular(a,id,b);}
 @Get(':id/invitaciones') @Header('Cache-Control','no-store') invitaciones(@Headers('authorization') a:unknown,@Param('id') id:string){return this.service.invitaciones(a,id);}
 @Post(':id/invitaciones') @Header('Cache-Control','no-store') invitar(@Headers('authorization') a:unknown,@Param('id') id:string,@Body() b:unknown){return this.service.invitar(a,id,b);}
 @Post(':id/invitaciones/:inv/resultado') @Header('Cache-Control','no-store') resultado(@Headers('authorization') a:unknown,@Param('id') id:string,@Param('inv') inv:string,@Body() b:unknown){return this.service.actualizarInvitacion(a,id,inv,b);}
}
