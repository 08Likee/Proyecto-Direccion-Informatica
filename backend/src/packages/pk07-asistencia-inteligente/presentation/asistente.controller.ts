import {Body,Controller,Get,Header,Headers,Param,Post,Query,StreamableFile} from '@nestjs/common';
import {descargaNombre} from '../../pk02-documental-solicitudes/business/archivos.model';
import {AsistenteService} from '../business/asistente.service';
@Controller('asistente')
export class AsistenteController{
 constructor(private readonly service:AsistenteService){}
 @Get('condiciones') @Header('Cache-Control','no-store') condiciones(@Headers('authorization') a:unknown){return this.service.condiciones(a);}
 @Post('condiciones/aceptar') @Header('Cache-Control','no-store') aceptar(@Headers('authorization') a:unknown,@Body() b:unknown){return this.service.aceptar(a,b);}
 @Post('condiciones/revocar') @Header('Cache-Control','no-store') revocar(@Headers('authorization') a:unknown,@Body() b:unknown){return this.service.revocar(a,b);}
 @Post('conversaciones/:id/titulo') @Header('Cache-Control','no-store') renombrar(@Headers('authorization') a:unknown,@Param('id') id:string,@Body() b:unknown){return this.service.renombrar(a,id,b);}
 @Get('catalogo') @Header('Cache-Control','no-store') catalogo(@Headers('authorization') a:unknown){return this.service.catalogo(a);}
 @Get('conversaciones') @Header('Cache-Control','no-store') listar(@Headers('authorization') a:unknown,@Query() q:unknown){return this.service.listar(a,q);}
 @Post('conversaciones') @Header('Cache-Control','no-store') crear(@Headers('authorization') a:unknown,@Body() b:unknown){return this.service.crear(a,b);}
 @Get('conversaciones/:id') @Header('Cache-Control','no-store') detalle(@Headers('authorization') a:unknown,@Param('id') id:string){return this.service.detalle(a,id);}
 @Get('conversaciones/:id/mensajes/:mensaje/fuentes/:ambito/:recurso') @Header('Cache-Control','no-store') fuente(@Headers('authorization') a:unknown,@Param('id') id:string,@Param('mensaje') m:string,@Param('ambito') k:string,@Param('recurso') r:string){return this.service.fuente(a,id,m,k,r);}
 @Post('conversaciones/:id/documento/revisar') @Header('Cache-Control','no-store') revisar(@Headers('authorization') a:unknown,@Param('id') id:string,@Headers('x-beta-nombre') n:unknown,@Headers('x-beta-analisis') m:unknown,@Body() b:unknown){return this.service.documento(a,id,n,m,b,false);}
 @Post('conversaciones/:id/documento/confirmar') @Header('Cache-Control','no-store') confirmar(@Headers('authorization') a:unknown,@Param('id') id:string,@Headers('x-beta-nombre') n:unknown,@Headers('x-beta-analisis') m:unknown,@Body() b:unknown){return this.service.documento(a,id,n,m,b,true);}
 @Get('conversaciones/:id/mensajes/:mensaje/documento/:archivo') @Header('Cache-Control','no-store') @Header('X-Content-Type-Options','nosniff') async original(@Headers('authorization') a:unknown,@Param('id') id:string,@Param('mensaje') m:string,@Param('archivo') f:string){const d=await this.service.original(a,id,m,f);return new StreamableFile(d.bytes,{type:'application/octet-stream',disposition:descargaNombre(d.nombre),length:d.bytes.length});}
 @Post('conversaciones/:id/voz/transcribir') @Header('Cache-Control','no-store') transcribir(@Headers('authorization') a:unknown,@Param('id') id:string,@Headers('x-beta-voz') m:unknown,@Body() b:unknown){return this.service.transcribir(a,id,m,b);}
 @Post('conversaciones/:id/interpretar') @Header('Cache-Control','no-store') interpretar(@Headers('authorization') a:unknown,@Param('id') id:string,@Body() b:unknown){return this.service.interpretar(a,id,b);}
 @Post('conversaciones/:id/mensajes') @Header('Cache-Control','no-store') enviar(@Headers('authorization') a:unknown,@Param('id') id:string,@Body() b:unknown){return this.service.enviar(a,id,b);}
}
