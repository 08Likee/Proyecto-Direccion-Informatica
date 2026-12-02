import {Body,Controller,Get,Header,Headers,Param,Patch,Post,Query} from '@nestjs/common';
import {InstitucionalService} from '../business/institucional.service';
@Controller('servicios')
export class InstitucionalController {
 constructor(private readonly s:InstitucionalService){}
 @Get('avisos') @Header('Cache-Control','no-store') notices(@Headers('authorization') a:unknown,@Query() q:unknown){return this.s.notices(a,q);}
 @Patch('avisos/:id') @Header('Cache-Control','no-store') mark(@Headers('authorization') a:unknown,@Param('id') id:string,@Body() b:unknown){return this.s.mark(a,id,b);}
 @Get('publicaciones') @Header('Cache-Control','no-store') list(@Headers('authorization') a:unknown,@Query() q:unknown){return this.s.list(a,q);}
 @Post('publicaciones') @Header('Cache-Control','no-store') create(@Headers('authorization') a:unknown,@Body() b:unknown){return this.s.create(a,b);}
 @Patch('publicaciones/:id') @Header('Cache-Control','no-store') edit(@Headers('authorization') a:unknown,@Param('id') id:string,@Body() b:unknown){return this.s.edit(a,id,b);}
 @Post('publicaciones/:id/version') @Header('Cache-Control','no-store') revise(@Headers('authorization') a:unknown,@Param('id') id:string,@Body() b:unknown){return this.s.revise(a,id,b);}
 @Post('publicaciones/:id/publicar') @Header('Cache-Control','no-store') publish(@Headers('authorization') a:unknown,@Param('id') id:string,@Body() b:unknown){return this.s.decide(a,id,b,'publish');}
 @Post('publicaciones/:id/retirar') @Header('Cache-Control','no-store') withdraw(@Headers('authorization') a:unknown,@Param('id') id:string,@Body() b:unknown){return this.s.decide(a,id,b,'withdraw');}
}
