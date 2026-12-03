const valid = (id:string) => /^[1-9][0-9]{0,18}$/.test(id) && BigInt(id)<=9223372036854775807n;
// A version identifier is a string: never round PostgreSQL BIGINT via Number.
export function readPublicLink(hash:string): string|null {
  const prefix='#publicaciones/';
  if (!hash.startsWith(prefix)) return null;
  const id=hash.slice(prefix.length);
  return valid(id)?id:'invalid';
}
export function publicLink(id:string): string {
  if (!valid(id)) throw new Error('Publicación no disponible');
  return '#publicaciones/'+id;
}
