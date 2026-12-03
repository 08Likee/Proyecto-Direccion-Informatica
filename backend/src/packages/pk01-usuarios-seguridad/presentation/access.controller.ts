import { Body, Controller, StreamableFile, Get, Header, Headers, HttpCode, Ip, Patch, Post, Query, Param } from '@nestjs/common';
import { AccessService } from '../business/access.service';
@Controller('cuenta')
export class AccessController {
  constructor(private readonly service:AccessService){}
  @Post('sesion') @HttpCode(200) @Header('Cache-Control','no-store') login(@Body() body:unknown,@Ip() ip:string){return this.service.login(body,ip);}
  @Get('perfil') @Header('Cache-Control','no-store') perfil(@Headers('authorization') auth:unknown){return this.service.perfil(auth);}
  @Post('salir') @HttpCode(200) @Header('Cache-Control','no-store') salir(@Headers('authorization') auth:unknown){return this.service.cerrar(auth);}
  @Patch('preferencias') @Header('Cache-Control','no-store') preferencias(@Headers('authorization') auth:unknown,@Body() body:unknown){return this.service.preferencias(auth,body);}
  @Patch('perfil') @Header('Cache-Control','no-store') nombre(@Headers('authorization') auth:unknown,@Body() body:unknown){return this.service.nombre(auth,body);}
  @Post('contrasena') @HttpCode(200) @Header('Cache-Control','no-store') cambiar(@Headers('authorization') auth:unknown,@Body() body:unknown){return this.service.cambiarContrasena(auth,body);}
  @Get('administracion') @Header('Cache-Control','no-store') consultar(@Headers('authorization') auth:unknown,@Query() query:unknown){return this.service.consultarCuentas(auth,query);}
  @Get('auditoria') @Header('Cache-Control','no-store') auditoria(@Headers('authorization') auth:unknown,@Query() query:unknown){return this.service.consultarAuditoria(auth,query);}
  @Get('auditoria/:id') @Header('Cache-Control','no-store') detalle(@Headers('authorization') auth:unknown,@Param('id') id:string){return this.service.detalleAuditoria(auth,id);}

  @Get('roles') @Header('Cache-Control','no-store') roles(@Headers('authorization') auth:unknown){return this.service.consultarRoles(auth);}
  @Post('roles') @Header('Cache-Control','no-store') crearRol(@Headers('authorization') auth:unknown,@Body() body:unknown){return this.service.crearRol(auth,body);}
  @Patch('roles/:id/permisos') @Header('Cache-Control','no-store') permisosRol(@Headers('authorization') auth:unknown,@Param('id') id:string,@Body() body:unknown){return this.service.modificarPermisosRol(auth,id,body);}

  @Get('administracion/:id') @Header('Cache-Control','no-store') fichaAdministrativa(@Headers('authorization') auth:unknown,@Param('id') id:string){return this.service.staffOptions(auth,id);}
  @Patch('administracion/:id') @Header('Cache-Control','no-store') modificarCuenta(@Headers('authorization') auth:unknown,@Param('id') id:string,@Body() body:unknown){return this.service.changeStaff(auth,id,body);}

  @Post('administracion') @Header('Cache-Control','no-store') crearCuenta(@Headers('authorization') auth:unknown,@Body() body:unknown){return this.service.createStaff(auth,body);}
  @Post('administracion/:id/invitacion') @HttpCode(200) @Header('Cache-Control','no-store') invitar(@Headers('authorization') auth:unknown,@Param('id') id:string,@Body() body:unknown){return this.service.resendInvitation(auth,id,body);}
  @Post('recuperacion') @HttpCode(200) @Header('Cache-Control','no-store') recuperar(@Body() body:unknown,@Ip() ip:string){return this.service.recoverAccess(body,ip);}
  @Post('credencial-inicial') @HttpCode(200) @Header('Cache-Control','no-store') canjear(@Body() body:unknown,@Ip() ip:string){return this.service.redeemAccess(body,ip);}

  @Get('transferencias') @Header('Cache-Control','no-store') transferencias(@Headers('authorization') auth:unknown){return this.service.transferencias(auth);}
  @Post('transferencias') @HttpCode(200) @Header('Cache-Control','no-store') operarTransferencia(@Headers('authorization') auth:unknown,@Body() body:unknown){return this.service.operarTransferencia(auth,body);}

  @Post('administracion/:id/correo') @HttpCode(200) @Header('Cache-Control','no-store') rectificarCorreo(@Headers('authorization') auth:unknown,@Param('id') id:string,@Body() body:unknown){return this.service.changeEmail(auth,id,body);}
  @Post('verificar-correo') @HttpCode(200) @Header('Cache-Control','no-store') verificarCorreo(@Body() body:unknown,@Ip() ip:string){return this.service.verifyEmail(body,ip);}

  @Get('perfil/fotografia') @Header('Cache-Control','no-store') @Header('X-Content-Type-Options','nosniff') async fotografia(@Headers('authorization') auth:unknown){const photo=await this.service.ownPhoto(auth);return new StreamableFile(photo.bytes,{type:photo.mime,length:photo.bytes.length});}
  @Post('perfil/fotografia') @HttpCode(200) @Header('Cache-Control','no-store') subirFotografia(@Headers('authorization') auth:unknown,@Headers('x-beta-confirmado') confirm:unknown,@Body() bytes:unknown){return this.service.savePhoto(auth,confirm,bytes);}
  @Post('perfil/fotografia/retirar') @HttpCode(200) @Header('Cache-Control','no-store') retirarFotografia(@Headers('authorization') auth:unknown,@Body() body:unknown){return this.service.removePhoto(auth,body);}

}
