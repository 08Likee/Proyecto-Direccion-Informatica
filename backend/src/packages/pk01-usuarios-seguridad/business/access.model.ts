import { createHash, randomBytes, scrypt, timingSafeEqual } from 'node:crypto';

export const SESSION_SECONDS = 8 * 60 * 60; // Propuesta beta, no política institucional aprobada.
const options = { N: 32768, r: 8, p: 3, maxmem: 64 * 1024 * 1024 };
const derive = (password: string, salt: Buffer): Promise<Buffer> => new Promise((resolve, reject) => {
  scrypt(password, salt, 32, options, (err, result) => err ? reject(err) : resolve(result));
});
export const correoValido = (x: unknown): x is string => typeof x === 'string' && x.length <= 254 && /^[^\s@]+@[^\s@]+\.[^\s@]+$/u.test(x.trim());
export const credencialValida = (x: unknown): x is string => typeof x === 'string' && x.length > 0 && Buffer.byteLength(x, 'utf8') <= 1024;
export const nombreValido = (x: unknown): x is string => typeof x === 'string' && x.length <= 120 && /^[\p{L}][\p{L}\p{M}]*(?:[ '\u2019-][\p{L}][\p{L}\p{M}]*)*$/u.test(x.trim());
export const idiomaValido = (x: unknown): x is 'es'|'en' => x === 'es' || x === 'en';
export const temaValido = (x: unknown): x is 'CLARO'|'OSCURO'|'AZUL_MARINO'|'AUTOMATICO' => x === 'CLARO' || x === 'OSCURO' || x === 'AZUL_MARINO' || x === 'AUTOMATICO';
export const tokenHash = (token: string) => createHash('sha256').update(token).digest('hex');
export const nuevoToken = () => randomBytes(32).toString('base64url');
export function bearer(header: unknown): string | undefined {
  return typeof header === 'string' && /^Bearer [A-Za-z0-9_-]{43}$/.test(header) ? header.slice(7) : undefined;
}
export async function crearHash(password: string): Promise<string> {
  if (!credencialValida(password)) throw new Error('Credencial no admitida');
  const salt = randomBytes(16);
  return `scrypt-v1$${salt.toString('hex')}$${(await derive(password, salt)).toString('hex')}`;
}
export async function verificarHash(password: string, stored: unknown): Promise<boolean> {
  if (!credencialValida(password)) return false;
  const match = typeof stored === 'string' ? /^scrypt-v1\$([a-f0-9]{32})\$([a-f0-9]{64})$/.exec(stored) : null;
  // También consume trabajo para cuentas inexistentes, inactivas o hashes no admitidos.
  const key = await derive(password, match ? Buffer.from(match[1], 'hex') : Buffer.alloc(16));
  return match !== null && timingSafeEqual(key, Buffer.from(match[2], 'hex'));
}
export class LimiteIntentos {
  private readonly attempts = new Map<string, { count: number; until: number }>();
  private readonly max: number;
  private readonly windowMs: number;
  private readonly capacity: number;
  constructor(max = 5, windowMs = 15 * 60_000, capacity = 10000) { this.max=max; this.windowMs=windowMs; this.capacity=capacity; }
  admitir(key: string, now = Date.now()): boolean {
    for (const [k, v] of this.attempts) if (v.until <= now) this.attempts.delete(k);
    const item = this.attempts.get(key);
    if (item) { if (item.count >= this.max) return false; item.count++; return true; }
    if (this.attempts.size >= this.capacity) return false;
    this.attempts.set(key, { count: 1, until: now + this.windowMs });
    return true;
  }
  limpiar(key: string) { this.attempts.delete(key); }
}
export function objetoExacto(value: unknown, keys: string[]): value is Record<string, unknown> {
  return !!value && typeof value === 'object' && !Array.isArray(value) && Object.keys(value).length === keys.length && keys.every(k => Object.hasOwn(value, k));
}

// Política beta acordada: mínimo 10 caracteres Unicode, cuatro categorías, máximo 1024 bytes.
export const nuevaCredencialValida=(x:unknown):x is string=>credencialValida(x)&&[...x].length>=10&&!/[\p{Cc}\p{Cf}]/u.test(x)&&/\p{Lu}/u.test(x)&&/\p{Ll}/u.test(x)&&/\p{Nd}/u.test(x)&&/[\p{P}\p{S}]/u.test(x);
export function cambioCredencial(body:unknown):{actual:string;nueva:string}|undefined {
  if(!objetoExacto(body,['actual','nueva','confirmacion'])||!credencialValida(body.actual)||!nuevaCredencialValida(body.nueva)||body.nueva!==body.confirmacion||body.actual===body.nueva)return;
  return {actual:body.actual,nueva:body.nueva};
}

export const ACCOUNT_READ_PERMISSION = 'CU01_CONSULTAR_CUENTAS_BETA';
export const ACCOUNT_STATES = ['PENDIENTE_ACTIVACION','ACTIVA','INACTIVA'] as const;
export type AccountFilters = {nombre:string|null;correo:string|null;identificador:string|null;rol:string|null;estado:string|null;pagina:number};
export function accountFilters(value:unknown):AccountFilters|undefined {
  if(!value || typeof value !== 'object' || Array.isArray(value))return;
  const q=value as Record<string,unknown>;
  if(Object.keys(q).some(k=>!['nombre','correo','identificador','rol','estado','pagina'].includes(k)))return;
  const read=(k:string,max:number):string|null|undefined=>{const v=q[k];if(v===undefined||v==='')return null;if(typeof v!=='string'||v.length>max||/[\p{Cc}\p{Cf}]/u.test(v))return undefined;return v.trim()||null;};
  const nombre=read('nombre',120),correo=read('correo',254),identificador=read('identificador',120),rol=read('rol',50),estado=read('estado',20);
  if(nombre===undefined||correo===undefined||identificador===undefined||rol===undefined||estado===undefined)return;
  if(correo&&!correoValido(correo))return;
  if(rol&&!/^[A-Z][A-Z0-9_]*$/.test(rol))return;
  if(estado&&!ACCOUNT_STATES.some(x=>x===estado))return;
  const raw=q.pagina??'1';if(typeof raw!=='string'||!/^\d{1,3}$/.test(raw))return;
  const pagina=Number(raw);if(pagina<1||pagina>500)return;
  return {nombre,correo:correo?.toLowerCase()??null,identificador,rol,estado,pagina};
}
export function canReadAccounts(p:{roles:string[];permisos:string[]}):boolean {
  return p.roles.includes('DIRECTOR')&&p.permisos.includes(ACCOUNT_READ_PERMISSION);
}
