import { Module } from '@nestjs/common';
import { AccessRepository } from './data/access.repository';
import { AccessService } from './business/access.service';
import { AccessController } from './presentation/access.controller';
@Module({providers:[AccessRepository,AccessService],controllers:[AccessController],exports:[AccessService]})
export class UsuariosSeguridadModule {}
