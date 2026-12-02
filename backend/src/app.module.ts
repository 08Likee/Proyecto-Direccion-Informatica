import { Module } from '@nestjs/common';
import { DocumentalSolicitudesModule } from './packages/pk02-documental-solicitudes/documental-solicitudes.module';
import { ServiciosInstitucionalesModule } from './packages/pk06-servicios-institucionales/servicios-institucionales.module';
import { UsuariosSeguridadModule } from './packages/pk01-usuarios-seguridad/usuarios-seguridad.module';
@Module({ imports: [ServiciosInstitucionalesModule, UsuariosSeguridadModule, DocumentalSolicitudesModule] })
export class AppModule {}
