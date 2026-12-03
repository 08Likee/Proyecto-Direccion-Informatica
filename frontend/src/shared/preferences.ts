export type Idioma = 'es' | 'en';
export type Tema = 'claro' | 'oscuro' | 'azul-marino' | 'auto';
export function idiomaValido(value: unknown): value is Idioma { return value === 'es' || value === 'en'; }
export function temaValido(value: unknown): value is Tema { return value === 'claro' || value === 'oscuro' || value === 'azul-marino' || value === 'auto'; }
export function leerPreferencia(key: string): string | null { try { return localStorage.getItem(key); } catch { return null; } }
export function guardarPreferencia(key: string, value: string): void { try { localStorage.setItem(key, value); } catch { /* sigue disponible durante la sesión */ } }

export type TemaPersistido = 'CLARO' | 'OSCURO' | 'AZUL_MARINO' | 'AUTOMATICO';
const themes: Record<TemaPersistido,Tema> = {CLARO:'claro',OSCURO:'oscuro',AZUL_MARINO:'azul-marino',AUTOMATICO:'auto'};
const persisted: Record<Tema,TemaPersistido> = {claro:'CLARO',oscuro:'OSCURO','azul-marino':'AZUL_MARINO',auto:'AUTOMATICO'};
export const toTheme = (value:TemaPersistido):Tema => themes[value];
export const fromTheme = (value:Tema):TemaPersistido => persisted[value];
export const PUBLIC_THEME_KEY = 'di-public-theme-v2';
// Versioned key preserves the former navy appearance without converting new dark choices on reload.
export function initialPublicTheme(current:unknown,legacy:unknown):Tema {
  if (temaValido(current)) return current;
  if (legacy === 'oscuro') return 'azul-marino';
  return temaValido(legacy) ? legacy : 'auto';
}
