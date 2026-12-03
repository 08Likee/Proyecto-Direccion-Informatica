import { createHash,randomUUID } from 'node:crypto';
import { constants } from 'node:fs';
import { mkdir,open,lstat } from 'node:fs/promises';
import { homedir } from 'node:os';
import { join } from 'node:path';
const pattern=/^beta-privado:([0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12})$/;
const MAX=50_000_000; // Paridad comprobada por archivos-beta.test.mjs.
export const sha256=(b:Buffer)=>createHash('sha256').update(b).digest('hex');
export type ArchivoGuardado={referencia:string;hash:string;tamano:number};
// Outside Git and the public frontend. Never accept paths from clients.
export class PrivateFiles {
 private readonly root:string;
 constructor(root=join(homedir(),'.di-beta-archivos')){this.root=root;}
 private path(reference:string){const m=pattern.exec(reference);if(!m)throw Error('Referencia de almacenamiento inválida');return join(this.root,m[1]);}
 private async checkRoot(create=true){if(create)await mkdir(this.root,{recursive:true,mode:0o700});const s=await lstat(this.root);if(!s.isDirectory()||s.isSymbolicLink()||(process.platform!=='win32'&&(s.mode&0o077)!==0))throw Error('Almacenamiento no disponible');}
 async save(bytes:Buffer):Promise<ArchivoGuardado>{
  if(!Buffer.isBuffer(bytes)||!bytes.length||bytes.length>MAX)throw Error('Tamaño no admitido');await this.checkRoot();
  const referencia='beta-privado:'+randomUUID();const f=await open(this.path(referencia),'wx',0o600);
  try{await f.writeFile(bytes);await f.sync();}finally{await f.close();}
  return {referencia,hash:sha256(bytes),tamano:bytes.length};
 }
 async read(meta:ArchivoGuardado):Promise<Buffer>{
  if(!Number.isSafeInteger(meta.tamano)||meta.tamano<1||meta.tamano>MAX||!/^[0-9a-f]{64}$/.test(meta.hash))throw Error('Metadatos inválidos');
  await this.checkRoot(false);const path=this.path(meta.referencia);const s=await lstat(path);if(!s.isFile()||s.isSymbolicLink()||s.nlink!==1||s.size!==meta.tamano||(process.platform!=='win32'&&(s.mode&0o077)!==0))throw Error('Archivo no disponible');
  const f=await open(path,constants.O_RDONLY|(constants.O_NOFOLLOW??0));try{const stat=await f.stat();if(!stat.isFile()||stat.nlink!==1||stat.dev!==s.dev||stat.ino!==s.ino||stat.size!==meta.tamano||(process.platform!=='win32'&&(stat.mode&0o077)!==0))throw Error('Archivo no disponible');const bytes=Buffer.alloc(meta.tamano);let n=0;while(n<bytes.length){const r=await f.read(bytes,n,bytes.length-n,n);if(!r.bytesRead)throw Error('Archivo incompleto');n+=r.bytesRead;}if((await f.stat()).size!==meta.tamano||sha256(bytes)!==meta.hash)throw Error('Integridad no verificada');return bytes;}finally{await f.close();}
 }
}
