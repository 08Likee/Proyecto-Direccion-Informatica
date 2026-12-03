import type {PublicationAttachment} from './publication-images';

export function pdfAttachment(value:unknown):value is PublicationAttachment {
 if(!value||typeof value!=='object')return false;
 const a=value as Partial<PublicationAttachment>;
 return typeof a.id==='string'&&/^[1-9][0-9]{0,18}$/.test(a.id)&&BigInt(a.id)<=9223372036854775807n&&
  typeof a.nombre==='string'&&a.nombre.length<=320&&/\.pdf$/i.test(a.nombre)&&
  typeof a.tamano==='string'&&/^\d{1,8}$/.test(a.tamano)&&Number(a.tamano)>=12&&Number(a.tamano)<=50_000_000&&a.mime==='application/pdf';
}

// Match the backend's accepted PDF envelope; this is not an antimalware scan.
export async function checkedPdfBlob(blob:Blob,a:PublicationAttachment):Promise<Blob>{
 if(!pdfAttachment(a)||blob.size!==Number(a.tamano))throw Error('PDF no válido');
 const header=new Uint8Array(await blob.slice(0,8).arrayBuffer());
 const tail=await blob.slice(-1024).text();
 if(!/^%PDF-[12]\.[0-9]$/.test(String.fromCharCode(...header))||!/%%EOF\s*$/.test(tail))throw Error('PDF no válido');
 return blob.slice(0,blob.size,'application/pdf');
}
