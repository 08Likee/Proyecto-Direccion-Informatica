import {createHash} from 'node:crypto';
import type {MailConfig} from './notice-mail';
export type SecurityMessage={correo:string;tipo:'ACTIVACION'|'RECUPERACION'|'VERIFICACION_CORREO';token:string};
export type SecurityDelivery='CAPTURADA_LOCAL'|'ACEPTADA_PROVEEDOR'|'FALLIDA'|'INCIERTA';
export async function sendSecurityMail(config:MailConfig,message:SecurityMessage,transport:typeof fetch=fetch):Promise<SecurityDelivery>{
 if(!config.allowed.includes(message.correo)||!/^[A-Za-z0-9_-]{43}$/.test(message.token)||!['ACTIVACION','RECUPERACION','VERIFICACION_CORREO'].includes(message.tipo))return 'FALLIDA';
 const link=new URL(config.origin);link.hash=new URLSearchParams({flujo:message.tipo,token:message.token}).toString();
 const key=createHash('sha256').update(message.token).digest('hex');
 const subjects={ACTIVACION:'Activación de cuenta',RECUPERACION:'Recuperación de acceso',VERIFICACION_CORREO:'Verificación de correo'};
 try{
  const r=await transport('https://api.resend.com/emails',{method:'POST',redirect:'error',headers:{Authorization:'Bearer '+config.apiKey,'Content-Type':'application/json','Idempotency-Key':`di-beta/security/${config.namespace}/${key}`},body:JSON.stringify({from:config.from,to:[message.correo],subject:subjects[message.tipo],text:`Utilice este enlace individual de un solo uso: ${link.href}\nSi no reconoce esta solicitud, ignore el mensaje.`}),signal:AbortSignal.timeout(8000)});
  if([400,401,403,404,422,429].includes(r.status))return 'FALLIDA';if(!r.ok)return 'INCIERTA';
  const data:unknown=await r.json();return data&&typeof data==='object'&&'id' in data&&typeof data.id==='string'&&/^[A-Za-z0-9_-]{1,100}$/.test(data.id)?'ACEPTADA_PROVEEDOR':'INCIERTA';
 }catch{return 'INCIERTA';}
}
