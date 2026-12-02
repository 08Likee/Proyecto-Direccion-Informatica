import { Module } from '@nestjs/common';
import { DatabaseModule } from '../../infrastructure/database/database.module';
import { PublicacionesController } from './presentation/publicaciones.controller';
import { PublicacionesRepository } from './data/publicaciones.repository';
import { PublicacionesService } from './business/publicaciones.service';
import { UsuariosSeguridadModule } from '../pk01-usuarios-seguridad/usuarios-seguridad.module';
import { InstitucionalController } from './presentation/institucional.controller';
import { InstitucionalService } from './business/institucional.service';
import { InstitucionalRepository, NoticeWorker } from './data/institucional.repository';
@Module({imports:[DatabaseModule,UsuariosSeguridadModule], controllers:[PublicacionesController,InstitucionalController], providers:[PublicacionesRepository, PublicacionesService,InstitucionalRepository,InstitucionalService,NoticeWorker]})
export class ServiciosInstitucionalesModule {}
