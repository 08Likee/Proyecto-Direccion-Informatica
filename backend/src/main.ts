import 'reflect-metadata';
import { NestFactory } from '@nestjs/core';
import { AppModule } from './app.module';
import { loadLocalEnvironment } from './infrastructure/database/local-environment';
import { DatabaseService } from './infrastructure/database/database.service';
import { AccessRepository } from './packages/pk01-usuarios-seguridad/data/access.repository';
async function bootstrap() {
  loadLocalEnvironment(__dirname);
  const app = await NestFactory.create(AppModule);
  app.setGlobalPrefix('api');
  app.enableShutdownHooks();
  await Promise.all([app.get(DatabaseService).checkConnection(),app.get(AccessRepository).checkConnection()]);
  await app.listen(3000, '127.0.0.1');
}
bootstrap().catch(() => { console.error('No se pudo iniciar el backend. Revisar configuración local.'); process.exitCode = 1; });
