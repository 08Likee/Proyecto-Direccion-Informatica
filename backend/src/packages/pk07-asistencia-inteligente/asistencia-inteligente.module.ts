import {Module} from '@nestjs/common';
import {UsuariosSeguridadModule} from '../pk01-usuarios-seguridad/usuarios-seguridad.module';
import {ServiciosInstitucionalesModule} from '../pk06-servicios-institucionales/servicios-institucionales.module';
import {AsistenteController} from './presentation/asistente.controller';
import {AsistenteService} from './business/asistente.service';
import {AsistenteRepository} from './data/asistente.repository';
import {GeneralLocal} from './business/proveedor-general';
@Module({imports:[UsuariosSeguridadModule,ServiciosInstitucionalesModule],controllers:[AsistenteController],providers:[AsistenteService,AsistenteRepository,GeneralLocal]})
export class AsistenciaInteligenteModule{}
