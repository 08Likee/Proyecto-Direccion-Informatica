export type Idioma = 'es' | 'en';
export type Tema = 'claro' | 'oscuro' | 'auto';
export function idiomaValido(value: unknown): value is Idioma { return value === 'es' || value === 'en'; }
export function temaValido(value: unknown): value is Tema { return value === 'claro' || value === 'oscuro' || value === 'auto'; }
export function leerPreferencia(key: string): string | null { try { return localStorage.getItem(key); } catch { return null; } }
export function guardarPreferencia(key: string, value: string): void { try { localStorage.setItem(key, value); } catch { /* sigue disponible durante la sesión */ } }
