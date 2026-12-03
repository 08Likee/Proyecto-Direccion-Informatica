import {useEffect,useState} from 'react';
import type {Idioma} from '../../shared/preferences';
import {unreadState,type UnreadState} from './toolbar-model';
export function NotificationShortcut({idioma,token,revision,onOpen,busy,current}:{idioma:Idioma;token:string;revision:number;onOpen:()=>void;busy:boolean;current:boolean}){
 const [state,setState]=useState<UnreadState>('unknown');
 useEffect(()=>{
   const lifetime=new AbortController();let running=false;
   setState('unknown');
   async function refresh(){
     if(running||lifetime.signal.aborted)return;
     running=true;
     try{
       const response=await fetch('/api/servicios/avisos?pagina=1&filtro=nuevos',{headers:{Authorization:`Bearer ${token}`},cache:'no-store',signal:AbortSignal.any([lifetime.signal,AbortSignal.timeout(15000)])});
       const next=response.ok?unreadState(await response.json()):'unknown';
       if(!lifetime.signal.aborted)setState(next);
     }catch{if(!lifetime.signal.aborted)setState('unknown');}finally{running=false;}
   }
   void refresh();const interval=setInterval(()=>void refresh(),30000);
   return()=>{lifetime.abort();clearInterval(interval);};
 },[token,revision,current]);
 const label=idioma==='es'?'Notificaciones':'Notifications';
 const description=idioma==='es'?(state==='unread'?'Hay avisos sin leer':state==='none'?'No hay avisos sin leer':'Estado de avisos no confirmado'):(state==='unread'?'Unread notices available':state==='none'?'No unread notices':'Notice status not confirmed');
 return <button type="button" className="secondary toolbar-bell" onClick={onOpen} disabled={busy} aria-current={current?'page':undefined} aria-label={`${label}: ${description}`} title={`${label}: ${description}`}>
   <svg aria-hidden="true" width="21" height="21" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.7" strokeLinecap="round" strokeLinejoin="round"><path d="M18 8a6 6 0 0 0-12 0c0 6-2 7-2 9h16c0-2-2-3-2-9M10 20a2 2 0 0 0 4 0"/></svg>
   {state==='unread'&&<span className="toolbar-unread" aria-hidden="true"/>}<span className="sr-only">{label}</span>
 </button>;
}
