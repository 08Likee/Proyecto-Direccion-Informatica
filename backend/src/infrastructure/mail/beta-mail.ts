import { mkdir, writeFile } from 'node:fs/promises';
import { homedir } from 'node:os';
import { join } from 'node:path';
import { randomUUID } from 'node:crypto';
// Development-only mailbox, outside the repository. No network delivery.
export const betaMailboxEnabled=()=>process.env.DI_BETA_MAIL_CAPTURE==='1';
export const betaMailboxDirectory=()=>join(homedir(),'.di-beta-mail');
export async function captureBetaMail(message:{correo:string;tipo:'ACTIVACION'|'RECUPERACION'|'VERIFICACION_CORREO';token:string},directory=betaMailboxDirectory()){
 if(!betaMailboxEnabled())throw new Error('Buzón beta deshabilitado');
 const url=new URL('http://127.0.0.1:5173/');
 url.hash=new URLSearchParams({flujo:message.tipo,token:message.token}).toString();
 await mkdir(directory,{recursive:true,mode:0o700});
 const file=join(directory,`${Date.now()}-${randomUUID()}.txt`);
 await writeFile(file,`BUZON LOCAL DE PRUEBAS — NO ENVIADO POR CORREO\nPara: ${message.correo}\nTipo: ${message.tipo}\nEnlace individual: ${url.href}\nElimine este mensaje después de usarlo.\n`,{encoding:'utf8',mode:0o600,flag:'wx'});
}
