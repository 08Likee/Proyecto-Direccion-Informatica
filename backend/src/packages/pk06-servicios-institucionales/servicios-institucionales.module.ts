import {ActividadesAntecedentesModule} from '../pk04-actividades-antecedentes/actividades-antecedentes.module';
import {ImportacionController} from './presentation/importacion.controller';
import {ImportacionService} from './business/importacion.service';
import {ImportacionRepository} from './data/importacion.repository';
import {BusquedaController} from './presentation/busqueda.controller';
import {BusquedaService} from './business/busqueda.service';
import {BusquedaRepository} from './data/busqueda.repository';
import { Module } from '@nestjs/common';
import { DatabaseModule } from '../../infrastructure/database/database.module';
import { PublicacionesController } from './presentation/publicaciones.controller';
import { PublicacionesRepository } from './data/publicaciones.repository';
import { PublicacionesService } from './business/publicaciones.service';
import { UsuariosSeguridadModule } from '../pk01-usuarios-seguridad/usuarios-seguridad.module';
import { InstitucionalController } from './presentation/institucional.controller';
import { InstitucionalService } from './business/institucional.service';
import { InstitucionalRepository, NoticeWorker } from './data/institucional.repository';
@Module({imports:[DatabaseModule,UsuariosSeguridadModule,ActividadesAntecedentesModule], controllers:[PublicacionesController,InstitucionalController,BusquedaController,ImportacionController], providers:[PublicacionesRepository, PublicacionesService,InstitucionalRepository,InstitucionalService,NoticeWorker,BusquedaService,BusquedaRepository,ImportacionRepository,ImportacionService],exports:[BusquedaService,BusquedaRepository]})
export class ServiciosInstitucionalesModule {}
