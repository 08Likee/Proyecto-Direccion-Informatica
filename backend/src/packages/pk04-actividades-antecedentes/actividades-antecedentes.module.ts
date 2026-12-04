import {Module} from '@nestjs/common';
import {UsuariosSeguridadModule} from '../pk01-usuarios-seguridad/usuarios-seguridad.module';
import {EventosRepository} from './data/eventos.repository';
import {EventosService} from './business/eventos.service';
import {AmbientesController,EventosController} from './presentation/eventos.controller';
import {AntecedentesRepository} from './data/antecedentes.repository';
import {AntecedentesService} from './business/antecedentes.service';
import {AntecedentesController} from './presentation/antecedentes.controller';
@Module({imports:[UsuariosSeguridadModule],providers:[EventosRepository,EventosService,AntecedentesRepository,AntecedentesService],controllers:[EventosController,AmbientesController,AntecedentesController],exports:[AntecedentesRepository,AntecedentesService]})
export class ActividadesAntecedentesModule {}
