import { Module } from '@nestjs/common';
import { UsuariosSeguridadModule } from '../pk01-usuarios-seguridad/usuarios-seguridad.module';
import { CorrespondenciaRepository } from './data/correspondencia.repository';
import { CorrespondenciaService } from './business/correspondencia.service';
import { CorrespondenciaController } from './presentation/correspondencia.controller';
import { SolicitudesRepository } from './data/solicitudes.repository';
import { SolicitudesService } from './business/solicitudes.service';
import { SolicitudesController } from './presentation/solicitudes.controller';
@Module({imports:[UsuariosSeguridadModule],providers:[CorrespondenciaRepository,CorrespondenciaService,SolicitudesRepository,SolicitudesService],controllers:[CorrespondenciaController,SolicitudesController]})
export class DocumentalSolicitudesModule {}
