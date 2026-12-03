import {betaMailboxEnabled,captureBetaMail} from './beta-mail';
import {noticeMailConfig} from './notice-mail';
import {sendSecurityMail,type SecurityMessage,type SecurityDelivery} from './security-mail.model';
export type {SecurityDelivery} from './security-mail.model';
export function securityMailConfig(env:NodeJS.ProcessEnv=process.env){
 if(env.DI_BETA_SECURITY_MAIL!=='1'||env.DI_BETA_MAIL_CAPTURE==='1')return null;
 return noticeMailConfig({...env,DI_BETA_NOTICE_MAIL:'1'});
}
export const securityMailAvailable=()=>process.env.DI_BETA_SECURITY_MAIL==='1'?!!securityMailConfig():betaMailboxEnabled();
export async function deliverSecurityMail(message:SecurityMessage):Promise<SecurityDelivery>{
 if(process.env.DI_BETA_SECURITY_MAIL==='1'){const c=securityMailConfig();return c?sendSecurityMail(c,message):'FALLIDA';}
 try{await captureBetaMail(message);return 'CAPTURADA_LOCAL';}catch{return 'FALLIDA';}
}
