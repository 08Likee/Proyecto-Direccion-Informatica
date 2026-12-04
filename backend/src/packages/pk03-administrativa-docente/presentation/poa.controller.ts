import {Body,Controller,Get,Header,Headers,Param,Post,Query,StreamableFile} from '@nestjs/common';
import {descargaNombre} from '../../pk02-documental-solicitudes/business/archivos.model';
import {PoaService} from '../business/poa.service';
@Controller('poa')
export class PoaController {
 constructor(private readonly service:PoaService){}
 @Get() @Header('Cache-Control','no-store') listar(@Headers('authorization') a:unknown,@Query() q:unknown){return this.service.listar(a,q);}
 @Get('responsables') @Header('Cache-Control','no-store') responsables(@Headers('authorization') a:unknown){return this.service.responsables(a);}
 @Post() @Header('Cache-Control','no-store') crear(@Headers('authorization') a:unknown,@Body() b:unknown){return this.service.crear(a,b);}
 @Post('alta-digital') @Header('Cache-Control','no-store') digital(@Headers('authorization') a:unknown,@Headers('x-beta-nombre') n:unknown,@Headers('x-beta-datos') d:unknown,@Headers('x-beta-confirmado') k:unknown,@Body() b:unknown){return this.service.crearDigital(a,n,d,k,b);}
 @Get(':plan') @Header('Cache-Control','no-store') detalle(@Headers('authorization') a:unknown,@Param('plan') p:string,@Query() q:unknown){return this.service.detalle(a,p,q);}
 @Get(':plan/presupuesto') @Header('Cache-Control','no-store') presupuesto(@Headers('authorization') a:unknown,@Param('plan') p:string){return this.service.presupuesto(a,p);}
 @Get(':plan/fuente') @Header('Cache-Control','no-store') fuente(@Headers('authorization') a:unknown,@Param('plan') p:string){return this.service.fuente(a,p);}
 @Get(':plan/fuente/:archivo') @Header('Cache-Control','no-store') @Header('X-Content-Type-Options','nosniff') async original(@Headers('authorization') a:unknown,@Param('plan') p:string,@Param('archivo') id:string){const doc=await this.service.descargar(a,p,null,id);return new StreamableFile(doc.bytes,{type:'application/octet-stream',disposition:descargaNombre(doc.nombre),length:doc.bytes.length});}
 @Post(':plan/actividades') @Header('Cache-Control','no-store') crearActividad(@Headers('authorization') a:unknown,@Param('plan') p:string,@Body() b:unknown){return this.service.guardarActividad(a,p,null,b);}
 @Get(':plan/actividades/:id') @Header('Cache-Control','no-store') actividad(@Headers('authorization') a:unknown,@Param('plan') p:string,@Param('id') id:string){return this.service.actividadDetalle(a,p,id);}
 @Post(':plan/actividades/:id/rectificar') @Header('Cache-Control','no-store') corregir(@Headers('authorization') a:unknown,@Param('plan') p:string,@Param('id') id:string,@Body() b:unknown){return this.service.guardarActividad(a,p,id,b);}
 @Post(':plan/actividades/:id/seguimientos') @Header('Cache-Control','no-store') seguimiento(@Headers('authorization') a:unknown,@Param('plan') p:string,@Param('id') id:string,@Body() b:unknown){return this.service.seguimiento(a,p,id,b);}
 @Post(':plan/actividades/:id/seguimientos/digital') @Header('Cache-Control','no-store') seguimientoDigital(@Headers('authorization') a:unknown,@Param('plan') p:string,@Param('id') id:string,@Headers('x-beta-nombre') n:unknown,@Headers('x-beta-datos') d:unknown,@Headers('x-beta-confirmado') k:unknown,@Body() b:unknown){return this.service.seguimientoDigital(a,p,id,n,d,k,b);}
 @Get(':plan/actividades/:id/evidencias') @Header('Cache-Control','no-store') evidencias(@Headers('authorization') a:unknown,@Param('plan') p:string,@Param('id') id:string){return this.service.evidencias(a,p,id);}
 @Get(':plan/actividades/:id/evidencias/:archivo') @Header('Cache-Control','no-store') @Header('X-Content-Type-Options','nosniff') async evidencia(@Headers('authorization') a:unknown,@Param('plan') p:string,@Param('id') id:string,@Param('archivo') archivo:string){const doc=await this.service.descargar(a,p,id,archivo);return new StreamableFile(doc.bytes,{type:'application/octet-stream',disposition:descargaNombre(doc.nombre),length:doc.bytes.length});}
}
