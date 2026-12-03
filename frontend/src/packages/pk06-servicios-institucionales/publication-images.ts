export type PublicationAttachment={id:string;nombre:string;tamano:string;mime:string};
const idValido=(id:string)=>/^[1-9][0-9]{0,18}$/.test(id)&&BigInt(id)<=9223372036854775807n;
export const imageMime=(mime:unknown):mime is 'image/png'|'image/jpeg'=>mime==='image/png'||mime==='image/jpeg';
export function imageAttachment(a:unknown):a is PublicationAttachment {
 if(!a||typeof a!=='object')return false;
 const x=a as Partial<PublicationAttachment>;
 return typeof x.id==='string'&&idValido(x.id)&&typeof x.nombre==='string'&&x.nombre.length>0&&typeof x.tamano==='string'&&/^\d{1,8}$/.test(x.tamano)&&Number(x.tamano)>=12&&Number(x.tamano)<=50_000_000&&imageMime(x.mime);
}
export function publicationAttachmentPath(version:string,archivo:string,privado=false){
 if(!idValido(version)||!idValido(archivo))throw Error('Identificador de publicación inválido');
 return `/api/${privado?'servicios/':''}publicaciones/${version}/adjuntos/${archivo}`;
}
// Do not compete with the two-slot server download gate. Queue at most one image
// transfer per page; canceled tasks never start a request.
export function createImageQueue(){
 let tail:Promise<unknown>=Promise.resolve();
 return function enqueue<T>(signal:AbortSignal,work:()=>Promise<T>):Promise<T>{
  const next=tail.then(()=>{if(signal.aborted)throw new DOMException('Cancelled','AbortError');return work()});
  tail=next.catch(()=>undefined);return next;
 };
}
// Shared by public PDF previews and raster images.
export const enqueuePublicationDownload=createImageQueue();
export async function checkedImageBlob(blob:Blob,a:PublicationAttachment){
 if(!imageAttachment(a)||blob.size!==Number(a.tamano))throw Error('Imagen no válida');
 const b=new Uint8Array(await blob.slice(0,8).arrayBuffer());
 const png=[137,80,78,71,13,10,26,10].every((x,i)=>b[i]===x);
 const jpeg=b[0]===255&&b[1]===216&&b[2]===255;
 if(a.mime==='image/png'?!png:!jpeg)throw Error('Imagen no válida');
 // The endpoint remains an attachment, application/octet-stream. Only allow raster
 // images whose type, size and signature match the validated server metadata.
 return blob.slice(0,blob.size,a.mime);
}

// Selection is not persistence. Never approve while an upload is pending or unconfirmed.
export function attachmentActionBlocked(working:boolean,selected:boolean,uncertain:boolean){return working||selected||uncertain;}
export function confirmedUpload(version:string,previousRevision:number,response:unknown,current:{id:string;revision:number;estado:string;adjuntos:PublicationAttachment[]}|undefined,selected:{name:string;size:number}):PublicationAttachment|undefined{
 if(!response||typeof response!=='object'||!current||current.id!==version||current.estado!=='BORRADOR'||current.revision<=previousRevision)return;
 const result=response as {id?:unknown;archivo?:unknown};
 if(result.id!==version||typeof result.archivo!=='string'||!idValido(result.archivo))return;
 const attachment=current.adjuntos.find(a=>a.id===result.archivo);
 if(!attachment||attachment.nombre!==selected.name||attachment.tamano!==String(selected.size))return;
 if(attachment.mime==='application/pdf'&&/\.pdf$/i.test(selected.name))return attachment;
 return imageAttachment(attachment)?attachment:undefined;
}
