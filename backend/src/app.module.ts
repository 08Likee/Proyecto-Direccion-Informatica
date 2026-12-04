import {AsistenciaInteligenteModule} from './packages/pk07-asistencia-inteligente/asistencia-inteligente.module';
import { ActividadesAntecedentesModule } from './packages/pk04-actividades-antecedentes/actividades-antecedentes.module';
import { AdministrativaDocenteModule } from './packages/pk03-administrativa-docente/administrativa-docente.module';
import { Module } from '@nestjs/common';
import { DocumentalSolicitudesModule } from './packages/pk02-documental-solicitudes/documental-solicitudes.module';
import { ServiciosInstitucionalesModule } from './packages/pk06-servicios-institucionales/servicios-institucionales.module';
import { UsuariosSeguridadModule } from './packages/pk01-usuarios-seguridad/usuarios-seguridad.module';
@Module({ imports: [AsistenciaInteligenteModule, ServiciosInstitucionalesModule, UsuariosSeguridadModule, DocumentalSolicitudesModule, AdministrativaDocenteModule, ActividadesAntecedentesModule] })
export class AppModule {}
