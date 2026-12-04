import {Module} from '@nestjs/common';
import {UsuariosSeguridadModule} from '../pk01-usuarios-seguridad/usuarios-seguridad.module';
import {ProfesionalesRepository} from './data/profesionales.repository';
import {ProfesionalesService} from './business/profesionales.service';
import {ProfesionalesController} from './presentation/profesionales.controller';
import {DocentesRepository} from './data/docentes.repository';
import {DocentesService} from './business/docentes.service';
import {DocentesController} from './presentation/docentes.controller';
import {PoaRepository} from './data/poa.repository';
import {PoaService} from './business/poa.service';
import {PoaController} from './presentation/poa.controller';
@Module({imports:[UsuariosSeguridadModule],providers:[ProfesionalesRepository,ProfesionalesService,DocentesRepository,DocentesService,PoaRepository,PoaService],controllers:[ProfesionalesController,DocentesController,PoaController]})
export class AdministrativaDocenteModule {}
