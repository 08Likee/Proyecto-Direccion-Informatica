import {useEffect,useState} from 'react';
import type {Idioma} from '../../shared/preferences';
import {enqueuePublicationDownload,publicationAttachmentPath} from './publication-images';
import type {PublicationAttachment} from './publication-images';
import {checkedPdfBlob,pdfAttachment} from './publication-pdfs';

type Props={version:string;attachments:PublicationAttachment[];idioma:Idioma};
export function PublicationPdfs({version,attachments,idioma}:Props){
 const [selected,setSelected]=useState<string|null>(null);
 const tr=(es:string,en:string)=>idioma==='es'?es:en;
 const pdfs=attachments.filter(pdfAttachment);
 if(!pdfs.length)return null;
 return <section className="publication-pdfs" aria-label={tr('Documentos PDF','PDF documents')}>
  <h4>{tr('Visualizar documentos PDF','View PDF documents')}</h4>
  {pdfs.map(a=><div key={a.id} className="publication-pdf">
   <div className="publication-pdf-tools"><strong>{a.nombre}</strong><button type="button" className="secondary" aria-expanded={selected===a.id} onClick={()=>setSelected(old=>old===a.id?null:a.id)}>{selected===a.id?tr('Cerrar vista previa','Close preview'):tr('Ver PDF','View PDF')}</button></div>
   {selected===a.id&&<PdfPreview key={version+':'+a.id+':'+a.tamano} version={version} attachment={a} idioma={idioma}/>}
  </div>)}
 </section>;
}
function PdfPreview({version,attachment,idioma}:{version:string;attachment:PublicationAttachment;idioma:Idioma}){
 const [url,setUrl]=useState(''),[failed,setFailed]=useState(false),[attempt,setAttempt]=useState(0);
 const {id,nombre,tamano,mime}=attachment;
 const tr=(es:string,en:string)=>idioma==='es'?es:en;
 useEffect(()=>{
  const c=new AbortController();let objectUrl='';setUrl('');setFailed(false);
  void enqueuePublicationDownload(c.signal,async()=>{
   const response=await fetch(publicationAttachmentPath(version,id),{cache:'no-store',redirect:'error',credentials:'omit',signal:AbortSignal.any([c.signal,AbortSignal.timeout(180000)])});
   if(!response.ok)throw Error('PDF no disponible');
   const length=response.headers.get('Content-Length');if(length!==null&&length!==tamano)throw Error('PDF no válido');
   const blob=await checkedPdfBlob(await response.blob(),{id,nombre,tamano,mime});
   if(!c.signal.aborted){objectUrl=URL.createObjectURL(blob);setUrl(objectUrl);}
  }).catch(()=>{if(!c.signal.aborted)setFailed(true);});
  return()=>{c.abort();if(objectUrl)URL.revokeObjectURL(objectUrl);};
 },[version,id,nombre,tamano,mime,attempt]);
 return <div className="publication-pdf-preview">
  {failed?<p role="alert">{tr('PDF no disponible para visualizar.','PDF unavailable for preview.')} <button type="button" className="secondary" onClick={()=>setAttempt(n=>n+1)}>{tr('Reintentar','Retry')}</button></p>:url?<iframe src={url} title={tr('Vista previa de ','Preview of ')+nombre} referrerPolicy="no-referrer" className="publication-pdf-frame"/>:<p role="status">{tr('Cargando PDF…','Loading PDF…')}</p>}
  <p className="subtle">{tr('La vista depende del visor PDF de tu navegador. Si no se muestra, utilizá la descarga de abajo.','Preview depends on your browser’s PDF viewer. If it is not displayed, use the download below.')}</p>
 </div>;
}
