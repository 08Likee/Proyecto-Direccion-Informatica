import {Controller,Get,Header,Headers,Param,Query} from '@nestjs/common';
import {BusquedaService} from '../business/busqueda.service';
@Controller('busqueda')
export class BusquedaController{
 constructor(private readonly service:BusquedaService){}
 @Get('catalogo') @Header('Cache-Control','no-store') catalogo(@Headers('authorization') a:unknown){return this.service.catalogo(a);}
 @Get() @Header('Cache-Control','no-store') buscar(@Headers('authorization') a:unknown,@Query() q:unknown){return this.service.buscar(a,q);}
 @Get(':ambito/:id') @Header('Cache-Control','no-store') fuente(@Headers('authorization') a:unknown,@Param('ambito') k:string,@Param('id') id:string,@Query() q:unknown){return this.service.fuente(a,k,id,q);}
}
