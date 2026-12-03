// The unread endpoint is paginated: never present its first page as a total.
export type UnreadState = 'unknown' | 'none' | 'unread';
export function unreadState(value:unknown):UnreadState {
 if(!value||typeof value!=='object'||!('registros' in value)||!Array.isArray(value.registros))return 'unknown';
 if(value.registros.length===0)return 'haySiguiente' in value&&value.haySiguiente===false?'none':'unknown';
 return value.registros.every(r=>r&&typeof r==='object'&&typeof r.id==='string'&&r.lectura===null)?'unread':'unknown';
}
export function preferenceChangeAllowed(saved:{idioma:string;tema:string},draft:{idioma:string;tema:string},screen:string):boolean {
 return screen!=='preferences'||(saved.idioma===draft.idioma&&saved.tema===draft.tema);
}
