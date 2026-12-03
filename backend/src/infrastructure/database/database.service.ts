import { Injectable, OnModuleDestroy, ServiceUnavailableException } from '@nestjs/common';
import { Pool, QueryResultRow } from 'pg';
import { databaseDiagnostic } from './database-diagnostic';
@Injectable()
export class DatabaseService implements OnModuleDestroy {
  private readonly pool: Pool | undefined;
  constructor() {
    const url = process.env.DATABASE_URL;
    if (!url) return;
    const parsed = new URL(url);
    if (!['postgres:', 'postgresql:'].includes(parsed.protocol) || decodeURIComponent(parsed.pathname.slice(1)) !== 'direccion_informatica_pruebas' || decodeURIComponent(parsed.username) !== 'di_beta_portal') {
      throw new Error('Esta beta solo admite el rol dedicado di_beta_portal y la base aislada direccion_informatica_pruebas.');
    }
    this.pool = new Pool({ connectionString: url, max: 4, connectionTimeoutMillis: 3000, statement_timeout: 5000, application_name: 'di-beta-portal' });
    this.pool.on('error', () => console.error('Conexión PostgreSQL inactiva perdida'));
  }
  async query<T extends QueryResultRow>(sql: string, parameters: unknown[] = []): Promise<T[]> {
    if (!this.pool) throw new ServiceUnavailableException('Contenido temporalmente no disponible');
    try { return (await this.pool.query<T>(sql, parameters)).rows; }
    catch { throw new ServiceUnavailableException('Contenido temporalmente no disponible'); }
  }
  async checkConnection(strict=false): Promise<void> {
    if (!this.pool) { console.warn('[DB-BETA] etapa=inicio_portal codigo=URL_AUSENTE'); if(strict)throw new Error('Conexion de aceptacion ausente'); return; }
    try { await this.pool.query('SELECT 1'); console.info('[DB-BETA] etapa=inicio_portal codigo=OK'); }
    catch (error) { console.error(databaseDiagnostic('inicio_portal',error)); if(strict)throw error; }
  }
  async onModuleDestroy() { await this.pool?.end(); }
}
