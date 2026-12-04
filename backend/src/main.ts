import 'reflect-metadata';
import type { NestExpressApplication } from '@nestjs/platform-express';
import { NestFactory } from '@nestjs/core';
import { AppModule } from './app.module';
import { createTransferGate, createDownloadGate } from './infrastructure/storage/transfer-gate';
import { MAX_ARCHIVO } from './packages/pk02-documental-solicitudes/business/archivos.model';
import { loadLocalEnvironment } from './infrastructure/database/local-environment';
import { DatabaseService } from './infrastructure/database/database.service';
import { AccessRepository } from './packages/pk01-usuarios-seguridad/data/access.repository';
export async function bootstrap(port = 3000, strictAcceptance = false) {
  // The guarded acceptance launcher has already validated explicit connections.
  if (!strictAcceptance) loadLocalEnvironment(__dirname);
  if (!strictAcceptance) {delete process.env.DI_BETA_IMPORTACION_LOCAL;delete process.env.DI_BETA_ASISTENTE_DOCUMENTAL_LOCAL;delete process.env.DI_BETA_IA_GENERAL_LOCAL;delete process.env.DI_BETA_IA_MODELO_LOCAL;delete process.env.DI_BETA_GROQ_FREE;delete process.env.DI_BETA_GROQ_SYNTHETIC;delete process.env.DI_BETA_GROQ_KEY;}
  const app = await NestFactory.create<NestExpressApplication>(AppModule);
  app.setGlobalPrefix('api');
  // Raw uploads only: regular JSON endpoints keep their original parser limit.
  app.use(createTransferGate(2, MAX_ARCHIVO));
  app.use(createDownloadGate(2));
  app.useBodyParser('raw',{type:'application/octet-stream',limit:MAX_ARCHIVO,inflate:false});
  app.enableShutdownHooks();
  try {
    await app.get(DatabaseService).checkConnection(strictAcceptance);
    await app.get(AccessRepository).checkConnection(strictAcceptance);
    await app.listen(port, '127.0.0.1');
    return app;
  } catch (error) {
    await app.close().catch(() => {});
    throw error;
  }
}
if (require.main === module) bootstrap().catch(() => { console.error('No se pudo iniciar el backend. Revisar configuración local.'); process.exitCode = 1; });
