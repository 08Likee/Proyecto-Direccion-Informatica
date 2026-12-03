import { Body,Controller,Get,Header,Headers,Param,Post,StreamableFile } from '@nestjs/common';
import { ArchivosService } from '../business/archivos.service';
import { CorrespondenciaService } from '../business/correspondencia.service';
import { SolicitudesService } from '../business/solicitudes.service';
import { descargaNombre } from '../business/archivos.model';
@Controller('archivos')
export class ArchivosController {
 constructor(private readonly service:ArchivosService,private readonly solicitudes:SolicitudesService,private readonly correspondencia:CorrespondenciaService){}
 @Get(':ambito/:id') @Header('Cache-Control','no-store') list(@Headers('authorization') a:unknown,@Param('ambito') k:string,@Param('id') id:string){return this.service.list(a,k,id);}
 @Post(':ambito/nueva') @Header('Cache-Control','no-store') create(@Headers('authorization') a:unknown,@Param('ambito') k:string,@Headers('x-beta-nombre') n:unknown,@Headers('x-beta-confirmado') confirm:unknown,@Headers('x-beta-datos') datos:unknown,@Body() bytes:unknown){return k==='correspondencia'?this.correspondencia.createDigital(a,n,confirm,datos,bytes):this.solicitudes.createDigital(a,k,n,confirm,datos,bytes);}
 @Post(':ambito/:id') @Header('Cache-Control','no-store') upload(@Headers('authorization') a:unknown,@Param('ambito') k:string,@Param('id') id:string,@Headers('x-beta-nombre') n:unknown,@Headers('x-beta-confirmado') confirm:unknown,@Body() bytes:unknown){return this.service.upload(a,k,id,n,confirm,bytes);}
 @Post(':ambito/:id/reutilizar') @Header('Cache-Control','no-store') reuse(@Headers('authorization') a:unknown,@Param('ambito') k:string,@Param('id') id:string,@Body() b:unknown){return this.service.reuse(a,k,id,b);}
 @Get(':ambito/:id/:archivo') @Header('Cache-Control','no-store') @Header('X-Content-Type-Options','nosniff') async download(@Headers('authorization') a:unknown,@Param('ambito') k:string,@Param('id') id:string,@Param('archivo') f:string){const doc=await this.service.download(a,k,id,f);return new StreamableFile(doc.bytes,{type:'application/octet-stream',disposition:descargaNombre(doc.nombre),length:doc.bytes.length});}
}
