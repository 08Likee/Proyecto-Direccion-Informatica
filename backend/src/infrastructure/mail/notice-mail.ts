// Canal externo beta: exclusivamente aviso generico. Nunca enviar documentos, motivos ni credenciales.
export type MailConfig={apiKey:string;from:string;allowed:string[];since:string;origin:string;namespace:string};
export type MailResult={estado:'ACEPTADO'|'FALLIDO'|'INDETERMINADO';codigo:string;ref:string|null};
const email=(s:string)=>s.length<=254&&/^[A-Za-z0-9.!#$%&'*+/=?^_`{|}~-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,63}$/.test(s);
const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
export function noticeMailConfig(env:NodeJS.ProcessEnv=process.env):MailConfig|null {
 if(env.DI_BETA_NOTICE_MAIL!=='1')return null;
 const apiKey=env.DI_BETA_RESEND_KEY??'',from=env.DI_BETA_MAIL_FROM??'',namespace=env.DI_BETA_MAIL_NAMESPACE??'',since=env.DI_BETA_MAIL_SINCE??'';
 const allowed=[...new Set((env.DI_BETA_MAIL_ALLOWED??'').split(',').map(x=>x.trim().toLowerCase()).filter(Boolean))];
 if(!/^re_[A-Za-z0-9_-]{8,250}$/.test(apiKey)||!email(from)||!uuid.test(namespace)||!allowed.length||allowed.length>20||!allowed.every(email)||!/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d{3})?Z$/.test(since)||!Number.isFinite(Date.parse(since)))return null;
 let u:URL;try{u=new URL(env.DI_BETA_MAIL_PORTAL??'');}catch{return null;}
 if(u.username||u.password||u.search||u.hash||u.pathname!=='/'||(u.protocol!=='https:'&&u.origin!=='http://127.0.0.1:5173'))return null;
 return {apiKey,from,allowed,since:new Date(since).toISOString(),origin:u.origin+'/',namespace};
}
const uncertain=():MailResult=>({estado:'INDETERMINADO',codigo:'RESULTADO_INCIERTO',ref:null});
export async function sendNoticeMail(config:MailConfig,recipient:string,notice:string,transport:typeof fetch=fetch):Promise<MailResult>{
 if(!config.allowed.includes(recipient)||!email(recipient)||!/^\d{1,19}$/.test(notice))return {estado:'FALLIDO',codigo:'DESTINO_NO_VIGENTE',ref:null};
 try{
  const response=await transport('https://api.resend.com/emails',{method:'POST',redirect:'error',headers:{Authorization:'Bearer '+config.apiKey,'Content-Type':'application/json','Idempotency-Key':`di-beta/${config.namespace}/${notice}`},body:JSON.stringify({from:config.from,to:[recipient],subject:'Aviso administrativo — Dirección de Informática',text:`Existe una actualización administrativa en su cuenta. Consulte el sistema institucional: ${config.origin}\nNo responda a este mensaje.`,}),signal:AbortSignal.timeout(8000)});
  if(response.status===429)return {estado:'FALLIDO',codigo:'LIMITADO_429',ref:null};
  if([400,401,403,404,422].includes(response.status))return {estado:'FALLIDO',codigo:'RECHAZADO',ref:null};
  if(!response.ok)return uncertain();
  const data:unknown=await response.json();const id=data&&typeof data==='object'&&'id' in data?data.id:null;
  if(typeof id!=='string'||!/^[A-Za-z0-9_-]{1,100}$/.test(id))return uncertain();
  return {estado:'ACEPTADO',codigo:'PROVEEDOR_ACEPTO',ref:id};
 }catch{return uncertain();}
}
