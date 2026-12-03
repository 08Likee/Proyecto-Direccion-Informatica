export interface AdjuntoPublico { id:string; nombre:string; tamano:string; mime:string; }
export interface PublicacionPublica {
  id: string;
  tipo: string;
  titulo: string;
  contenido: string | null;
  fechaPublicacion: string;
  portada?: AdjuntoPublico | null;
  adjuntos?: AdjuntoPublico[];
}
export const CATEGORIAS = ['COMUNICADO', 'CRONOGRAMA', 'EVENTO', 'TALLER', 'LISTADO_RESULTADOS'] as const;
export function idValido(value: string): boolean {
  return /^[1-9][0-9]{0,18}$/.test(value) && BigInt(value) <= 9223372036854775807n;
}
export function categoriaValida(value: string): boolean {
  return (CATEGORIAS as readonly string[]).includes(value);
}
export function paginaValida(value: string): boolean {
  return /^[1-9][0-9]{0,3}$/.test(value) && Number(value) <= 1000;
}
