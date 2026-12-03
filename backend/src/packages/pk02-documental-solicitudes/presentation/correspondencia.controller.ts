import { Body, Controller, Get, Header, Headers, Param, Patch, Post, Query } from '@nestjs/common';
import { CorrespondenciaService } from '../business/correspondencia.service';
@Controller('correspondencia')
export class CorrespondenciaController {
 constructor(private readonly service:CorrespondenciaService){}
 @Get() @Header('Cache-Control','no-store') list(@Headers('authorization') auth:unknown,@Query() query:unknown){return this.service.list(auth,query);}
 @Get(':id') @Header('Cache-Control','no-store') detail(@Headers('authorization') auth:unknown,@Param('id') id:string){return this.service.detail(auth,id);}
 @Post() @Header('Cache-Control','no-store') create(@Headers('authorization') auth:unknown,@Body() body:unknown){return this.service.create(auth,body);}
 @Patch(':id') @Header('Cache-Control','no-store') correct(@Headers('authorization') auth:unknown,@Param('id') id:string,@Body() body:unknown){return this.service.correct(auth,id,body);}
 @Post(':id/actuaciones') @Header('Cache-Control','no-store') action(@Headers('authorization') auth:unknown,@Param('id') id:string,@Body() body:unknown){return this.service.action(auth,id,body);}
}
