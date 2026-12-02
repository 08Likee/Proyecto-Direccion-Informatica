import { Body,Controller,Get,Header,Headers,Param,Patch,Post,Query } from '@nestjs/common';
import { SolicitudesService } from '../business/solicitudes.service';
@Controller('solicitudes')
export class SolicitudesController {
 constructor(private readonly s:SolicitudesService){}
 @Get(':categoria/periodos') @Header('Cache-Control','no-store') catalog(@Headers('authorization') a:unknown,@Param('categoria') k:string){return this.s.catalog(a,k);}
 @Get(':categoria') @Header('Cache-Control','no-store') list(@Headers('authorization') a:unknown,@Param('categoria') k:string,@Query() q:unknown){return this.s.list(a,k,q);}
 @Get(':categoria/:id') @Header('Cache-Control','no-store') detail(@Headers('authorization') a:unknown,@Param('categoria') k:string,@Param('id') id:string){return this.s.detail(a,k,id);}
 @Get(':categoria/:id/respaldos') @Header('Cache-Control','no-store') docs(@Headers('authorization') a:unknown,@Param('categoria') k:string,@Param('id') id:string){return this.s.docs(a,k,id);}
 @Post(':categoria') @Header('Cache-Control','no-store') create(@Headers('authorization') a:unknown,@Param('categoria') k:string,@Body() b:unknown){return this.s.create(a,k,b);}
 @Patch(':categoria/:id') @Header('Cache-Control','no-store') correct(@Headers('authorization') a:unknown,@Param('categoria') k:string,@Param('id') id:string,@Body() b:unknown){return this.s.correct(a,k,id,b);}
 @Post(':categoria/:id/decision') @Header('Cache-Control','no-store') resolve(@Headers('authorization') a:unknown,@Param('categoria') k:string,@Param('id') id:string,@Body() b:unknown){return this.s.resolve(a,k,id,b);}
}
