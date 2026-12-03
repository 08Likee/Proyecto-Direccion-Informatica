import {useEffect,useRef,useState} from 'react';
import type {Idioma} from '../../shared/preferences';
import {checkedImageBlob,enqueuePublicationDownload,imageAttachment,publicationAttachmentPath} from './publication-images';
import type {PublicationAttachment} from './publication-images';
export function PublicationImage({version,attachment,idioma,token,onExpired,cover=false}:{version:string;attachment:PublicationAttachment;idioma:Idioma;token?:string;onExpired?:()=>void;cover?:boolean}){
 const ref=useRef<HTMLElement>(null),[visible,setVisible]=useState(false),[attempt,setAttempt]=useState(0),[url,setUrl]=useState(''),[error,setError]=useState(false);
 const tr=(es:string,en:string)=>idioma==='es'?es:en;
 const expired=useRef(onExpired);useEffect(()=>{expired.current=onExpired},[onExpired]);
 const valid=imageAttachment(attachment);
 const {id,nombre,tamano,mime}=attachment;
 useEffect(()=>{
  const node=ref.current;if(!node)return;
  if(typeof IntersectionObserver==='undefined'){setVisible(true);return;}
  const observer=new IntersectionObserver(entries=>{if(entries.some(e=>e.isIntersecting)){setVisible(true);observer.disconnect();}},{rootMargin:'100px'});
  observer.observe(node);return()=>observer.disconnect();
 },[valid]);
 useEffect(()=>{
  setUrl('');setError(false);if(!visible||!valid)return;
  const c=new AbortController();let objectUrl='';
  void enqueuePublicationDownload(c.signal,async()=>{
   const response=await fetch(publicationAttachmentPath(version,id,!!token),{cache:'no-store',redirect:'error',credentials:'same-origin',headers:token?{Authorization:'Bearer '+token}:{},signal:AbortSignal.any([c.signal,AbortSignal.timeout(180000)])});
   if(response.status===401&&token&&!c.signal.aborted)expired.current?.();
   if(!response.ok)throw Error('Imagen no disponible');
   const length=response.headers.get('Content-Length');if(length!==null&&length!==tamano)throw Error('Imagen no válida');
   const blob=await checkedImageBlob(await response.blob(),{id,nombre,tamano,mime});
   if(!c.signal.aborted){objectUrl=URL.createObjectURL(blob);setUrl(objectUrl);}
  }).catch(()=>{if(!c.signal.aborted)setError(true)});
  return()=>{c.abort();if(objectUrl)URL.revokeObjectURL(objectUrl);};
 },[version,id,nombre,tamano,mime,token,visible,valid,attempt]);
 if(!valid)return null;
 return <figure ref={ref} className={cover?'publication-image publication-cover':'publication-image'}>{error?<div className="publication-image-status"><p role="status">{tr('Imagen no disponible.','Image unavailable.')}</p><button type="button" className="secondary" onClick={()=>setAttempt(n=>n+1)}>{tr('Reintentar imagen','Retry image')}</button></div>:url?<img src={url} alt={tr('Imagen adjunta: ','Attached image: ')+nombre} decoding="async" onError={()=>setError(true)}/>:<p className="publication-image-status" role="status">{tr('Cargando imagen…','Loading image…')}</p>}{!cover&&<figcaption>{nombre}</figcaption>}</figure>;
}
