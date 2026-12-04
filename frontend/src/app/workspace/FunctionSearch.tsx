import { useEffect, useId, useState } from 'react';
import type { KeyboardEvent } from 'react';
import type { Idioma } from '../../shared/preferences';
import { searchFunctions } from './navigation';
import type { Rights, LiveScreen } from './navigation';

export function FunctionSearch({idioma,rights,busy,onNavigate}:{idioma:Idioma;rights:Rights;busy:boolean;onNavigate:(screen:LiveScreen)=>void}){
 const es=idioma==='es', listId=useId();
 const [query,setQuery]=useState(''),[open,setOpen]=useState(false),[active,setActive]=useState<LiveScreen>();
 const hits=searchFunctions(query,idioma,rights), shown=open&&!busy&&!!query.trim();
 const index=hits.findIndex(x=>x.id===active);
 useEffect(()=>{if(shown&&index>=0)document.getElementById(`${listId}-${hits[index].id}`)?.scrollIntoView({block:'nearest',behavior:'instant'});},[shown,active,index,listId]);
 const choose=(id:LiveScreen)=>{if(busy||!hits.some(x=>x.id===id))return;setQuery('');setOpen(false);setActive(undefined);onNavigate(id);};
 const key=(e:KeyboardEvent<HTMLInputElement>)=>{
  if(e.key==='Escape'){setOpen(false);setActive(undefined);return;}
  if(e.key==='ArrowDown'||e.key==='ArrowUp'){e.preventDefault();setOpen(true);if(hits.length)setActive(hits[(index<0?(e.key==='ArrowDown'?0:hits.length-1):(index+(e.key==='ArrowDown'?1:-1)+hits.length)%hits.length)].id);}
  if(e.key==='Enter'&&shown&&hits.length){e.preventDefault();choose(hits[index<0?0:index].id);}
 };
 return <div className="function-search" onBlur={e=>{if(!e.currentTarget.contains(e.relatedTarget)){setOpen(false);setActive(undefined);}}}>
  <svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.7" aria-hidden="true"><circle cx="10" cy="10" r="6.5"/><path d="m15 15 6 6"/></svg>
  <input type="search" role="combobox" aria-label={es?'Buscar funcionalidades':'Find functions'} placeholder={es?'Buscar funcionalidades…':'Find functions…'} autoComplete="off" maxLength={120} value={query} disabled={busy} aria-autocomplete="list" aria-expanded={shown&&hits.length>0} aria-controls={shown&&hits.length?listId:undefined} aria-activedescendant={shown&&index>=0?`${listId}-${hits[index].id}`:undefined} onFocus={()=>setOpen(true)} onChange={e=>{setQuery(e.target.value);setOpen(true);setActive(undefined);}} onKeyDown={key}/>
  {shown&&(hits.length?<ul id={listId} role="listbox" aria-label={es?'Funciones disponibles':'Available functions'} className="function-search-results">{hits.map(x=><li key={x.id} id={`${listId}-${x.id}`} role="option" aria-selected={active===x.id} onPointerDown={e=>e.preventDefault()} onClick={()=>choose(x.id)}><strong>{x[idioma]}</strong><small>{es?x.descriptionEs:x.descriptionEn}</small></li>)}</ul>:<p role="status" className="function-search-results">{es?'No hay funciones disponibles que coincidan.':'No matching available functions.'}</p>)}
 </div>;
}
