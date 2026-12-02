// Diagnóstico local: nunca registrar consultas, parámetros, mensajes ni secretos.
export function databaseDiagnostic(stage: string, error: unknown): string {
  const e = error && typeof error === 'object' ? error as Record<string, unknown> : {};
  const safe = (value: unknown) => typeof value === 'string' && /^[A-Za-z0-9_]{1,100}$/.test(value) ? value : undefined;
  const fields = [ ['etapa', safe(stage)], ['codigo', safe(e.code)], ['esquema', safe(e.schema)], ['tabla', safe(e.table)], ['columna', safe(e.column)], ['restriccion', safe(e.constraint)], ['rutina', safe(e.routine)] ];
  return '[DB-BETA] ' + fields.filter(([, value]) => value !== undefined).map(([key, value]) => `${key}=${value}`).join(' ');
}
