import { Module } from '@nestjs/common';
import { UsuariosSeguridadModule } from '../pk01-usuarios-seguridad/usuarios-seguridad.module';
import { CorrespondenciaRepository } from './data/correspondencia.repository';
import { CorrespondenciaService } from './business/correspondencia.service';
import { CorrespondenciaController } from './presentation/correspondencia.controller';
import { SolicitudesRepository } from './data/solicitudes.repository';
import { SolicitudesService } from './business/solicitudes.service';
import { SolicitudesController } from './presentation/solicitudes.controller';
import { ArchivosRepository } from './data/archivos.repository';
import { ArchivosService } from './business/archivos.service';
import { ArchivosController } from './presentation/archivos.controller';
@Module({imports:[UsuariosSeguridadModule],providers:[CorrespondenciaRepository,CorrespondenciaService,SolicitudesRepository,SolicitudesService,ArchivosRepository,ArchivosService],controllers:[CorrespondenciaController,SolicitudesController,ArchivosController]})
export class DocumentalSolicitudesModule {}
