import {Body,Controller,Get,Header,Headers,Param,Patch,Post,Query,StreamableFile} from '@nestjs/common';
import {descargaNombre} from '../../pk02-documental-solicitudes/business/archivos.model';
import {InstitucionalService} from '../business/institucional.service';
@Controller('servicios')
export class InstitucionalController {
 constructor(private readonly s:InstitucionalService){}
 @Get('avisos') @Header('Cache-Control','no-store') notices(@Headers('authorization') a:unknown,@Query() q:unknown){return this.s.notices(a,q);}
 @Patch('avisos/:id') @Header('Cache-Control','no-store') mark(@Headers('authorization') a:unknown,@Param('id') id:string,@Body() b:unknown){return this.s.mark(a,id,b);}
 @Get('push') @Header('Cache-Control','no-store') pushStatus(@Headers('authorization') a:unknown){return this.s.pushStatus(a);}
 @Post('push/registrar') @Header('Cache-Control','no-store') pushRegister(@Headers('authorization') a:unknown,@Body() b:unknown){return this.s.pushRegister(a,b);}
 @Post('push/consultar') @Header('Cache-Control','no-store') pushCheck(@Headers('authorization') a:unknown,@Body() b:unknown){return this.s.pushCheck(a,b);}
 @Post('push/revocar') @Header('Cache-Control','no-store') pushRevoke(@Headers('authorization') a:unknown,@Body() b:unknown){return this.s.pushRevoke(a,b);}
 @Get('publicaciones') @Header('Cache-Control','no-store') list(@Headers('authorization') a:unknown,@Query() q:unknown){return this.s.list(a,q);}
 @Post('publicaciones') @Header('Cache-Control','no-store') create(@Headers('authorization') a:unknown,@Body() b:unknown){return this.s.create(a,b);}
 @Patch('publicaciones/:id') @Header('Cache-Control','no-store') edit(@Headers('authorization') a:unknown,@Param('id') id:string,@Body() b:unknown){return this.s.edit(a,id,b);}
 @Post('publicaciones/:id/version') @Header('Cache-Control','no-store') revise(@Headers('authorization') a:unknown,@Param('id') id:string,@Body() b:unknown){return this.s.revise(a,id,b);}
 @Post('publicaciones/:id/publicar') @Header('Cache-Control','no-store') publish(@Headers('authorization') a:unknown,@Param('id') id:string,@Body() b:unknown){return this.s.decide(a,id,b,'publish');}
 @Post('publicaciones/:id/retirar') @Header('Cache-Control','no-store') withdraw(@Headers('authorization') a:unknown,@Param('id') id:string,@Body() b:unknown){return this.s.decide(a,id,b,'withdraw');}
 @Post('publicaciones/:id/adjuntos') @Header('Cache-Control','no-store') upload(@Headers('authorization') a:unknown,@Param('id') id:string,@Headers('x-beta-nombre') n:unknown,@Headers('x-beta-confirmado') confirm:unknown,@Headers('x-beta-revision') rev:unknown,@Body() b:unknown){return this.s.uploadAttachment(a,id,n,confirm,rev,b);}
 @Post('publicaciones/:id/adjuntos/:archivo/retirar') @Header('Cache-Control','no-store') remove(@Headers('authorization') a:unknown,@Param('id') id:string,@Param('archivo') archivo:string,@Body() b:unknown){return this.s.removeAttachment(a,id,archivo,b);}
 @Get('publicaciones/:id/adjuntos/:archivo') @Header('Cache-Control','no-store') @Header('X-Content-Type-Options','nosniff') async attachment(@Headers('authorization') a:unknown,@Param('id') id:string,@Param('archivo') archivo:string){const f=await this.s.attachment(a,id,archivo);return new StreamableFile(f.bytes,{type:'application/octet-stream',disposition:descargaNombre(f.nombre),length:f.bytes.length});}
 @Get('resultados/periodos') @Header('Cache-Control','no-store') periods(@Headers('authorization') a:unknown){return this.s.periods(a);}
 @Get('resultados/candidatos') @Header('Cache-Control','no-store') candidates(@Headers('authorization') a:unknown,@Query() q:unknown){return this.s.candidates(a,q);}
 @Post('resultados') @Header('Cache-Control','no-store') createResults(@Headers('authorization') a:unknown,@Body() b:unknown){return this.s.createResults(a,b);}
 @Get('resultados/:id') @Header('Cache-Control','no-store') resultDetail(@Headers('authorization') a:unknown,@Param('id') id:string){return this.s.resultDetail(a,id);}
 @Post('resultados/:id/corregir') @Header('Cache-Control','no-store') correctResults(@Headers('authorization') a:unknown,@Param('id') id:string,@Body() b:unknown){return this.s.correctResults(a,id,b);}
 @Post('resultados/:id/publicar') @Header('Cache-Control','no-store') publishResults(@Headers('authorization') a:unknown,@Param('id') id:string,@Body() b:unknown){return this.s.publishResults(a,id,b);}

}
