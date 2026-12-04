import {Body,Controller,Get,Header,Headers,Param,Post,Query,StreamableFile,NotFoundException} from '@nestjs/common';
import {descargaNombre} from '../../pk02-documental-solicitudes/business/archivos.model';
import {AntecedentesService} from '../business/antecedentes.service';
import type {Ambito} from '../business/antecedentes.model';
const ambito=(s:string):Ambito=>{if(s==='titulacion'||s==='investigacion')return s;throw new NotFoundException('Ámbito no disponible');};
@Controller('antecedentes')
export class AntecedentesController{
 constructor(private readonly s:AntecedentesService){}
 @Get('titulacion/planes') @Header('Cache-Control','no-store') planes(@Headers('authorization') a:unknown){return this.s.planes(a);}
 @Get(':tipo') @Header('Cache-Control','no-store') listar(@Headers('authorization') a:unknown,@Param('tipo') k:string,@Query() q:unknown){return this.s.listar(a,ambito(k),q);}
 @Post(':tipo/coincidencias') @Header('Cache-Control','no-store') revisar(@Headers('authorization') a:unknown,@Param('tipo') k:string,@Body() b:unknown){return this.s.revisar(a,ambito(k),b);}
 @Post(':tipo') @Header('Cache-Control','no-store') crear(@Headers('authorization') a:unknown,@Param('tipo') k:string,@Body() b:unknown){return this.s.guardar(a,ambito(k),b);}
 @Post(':tipo/alta-digital') @Header('Cache-Control','no-store') digital(@Headers('authorization') a:unknown,@Param('tipo') k:string,@Headers('x-beta-nombre') n:unknown,@Headers('x-beta-datos') d:unknown,@Headers('x-beta-confirmado') ok:unknown,@Body() b:unknown){return this.s.digital(a,ambito(k),n,d,ok,b);}
 @Get(':tipo/:id') @Header('Cache-Control','no-store') detalle(@Headers('authorization') a:unknown,@Param('tipo') k:string,@Param('id') id:string){return this.s.detalle(a,ambito(k),id);}
 @Post(':tipo/:id/rectificar') @Header('Cache-Control','no-store') rectificar(@Headers('authorization') a:unknown,@Param('tipo') k:string,@Param('id') id:string,@Body() b:unknown){return this.s.guardar(a,ambito(k),b,id);}
 @Post(':tipo/:id/rectificar/digital') @Header('Cache-Control','no-store') rectificarDigital(@Headers('authorization') a:unknown,@Param('tipo') k:string,@Param('id') id:string,@Headers('x-beta-nombre') n:unknown,@Headers('x-beta-datos') d:unknown,@Headers('x-beta-confirmado') ok:unknown,@Body() b:unknown){return this.s.digital(a,ambito(k),n,d,ok,b,id);}
 @Get(':tipo/:id/archivos') @Header('Cache-Control','no-store') archivos(@Headers('authorization') a:unknown,@Param('tipo') k:string,@Param('id') id:string){return this.s.archivos(a,ambito(k),id);}
 @Get(':tipo/:id/archivos/:archivo') @Header('Cache-Control','no-store') @Header('X-Content-Type-Options','nosniff') async descargar(@Headers('authorization') a:unknown,@Param('tipo') k:string,@Param('id') id:string,@Param('archivo') f:string){const doc=await this.s.descargar(a,ambito(k),id,f);return new StreamableFile(doc.bytes,{type:'application/octet-stream',disposition:descargaNombre(doc.nombre),length:doc.bytes.length});}
}
