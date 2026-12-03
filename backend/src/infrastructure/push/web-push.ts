import {createCipheriv,createDecipheriv,createHash,createPrivateKey,createPublicKey,randomBytes,sign,type KeyObject} from 'node:crypto';
export type PushConfig={key:KeyObject;publicKey:string;storage:Buffer;subject:string;allowed:string[];since:string};
export type PushResult={estado:'ACEPTADO'|'FALLIDO'|'INDETERMINADO';codigo:string};
const canonical64=(s:string)=>/^[A-Za-z0-9_-]+$/.test(s)&&Buffer.from(s,'base64url').toString('base64url')===s;
export function pushConfig(env:NodeJS.ProcessEnv=process.env):PushConfig|null{
 if(env.DI_BETA_PUSH!=='1')return null;
 const privateKey=env.DI_BETA_PUSH_VAPID_PRIVATE??'',storage=env.DI_BETA_PUSH_STORAGE_KEY??'',subject=env.DI_BETA_PUSH_SUBJECT??'',since=env.DI_BETA_PUSH_SINCE??'';
 const allowed=[...new Set((env.DI_BETA_PUSH_ALLOWED??'').split(',').map(x=>x.trim().toLowerCase()).filter(Boolean))];
 if(!canonical64(privateKey)||privateKey.length>512||!canonical64(storage)||Buffer.from(storage,'base64url').length!==32||!/^mailto:[A-Za-z0-9.!#$%&'*+/=?^_`{|}~-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,63}$/.test(subject)||subject.length>254||!allowed.length||allowed.length>20||!allowed.every(x=>x.length<=254&&/^[^\s@]+@[^\s@]+\.[A-Za-z]{2,63}$/.test(x))||!/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d{3})?Z$/.test(since)||!Number.isFinite(Date.parse(since)))return null;
 try{const key=createPrivateKey({key:Buffer.from(privateKey,'base64url'),type:'pkcs8',format:'der'});const jwk=createPublicKey(key).export({format:'jwk'});if(jwk.kty!=='EC'||jwk.crv!=='P-256'||!jwk.x||!jwk.y)return null;return {key,publicKey:Buffer.concat([Buffer.from([4]),Buffer.from(jwk.x,'base64url'),Buffer.from(jwk.y,'base64url')]).toString('base64url'),storage:Buffer.from(storage,'base64url'),subject,allowed,since:new Date(since).toISOString()};}catch{return null;}
}
// Explicit provider/path allowlist prevents arbitrary requests to user-supplied URLs. No redirects.
export function pushEndpoint(v:unknown):string|null{
 if(typeof v!=='string'||v.length>2048||/[\s\\%]/.test(v))return null;
 try{const u=new URL(v);if(u.href!==v||u.protocol!=='https:'||u.username||u.password||u.port||u.search||u.hash)return null;
  const path=u.hostname==='fcm.googleapis.com'?/^\/fcm\/send\/[A-Za-z0-9_:\-]+$/:u.hostname==='updates.push.services.mozilla.com'?/^\/wpush\/v2\/[A-Za-z0-9_\-]+$/:null;
  return path?.test(u.pathname)?u.href:null;
 }catch{return null;}
}
export const pushReference=(endpoint:string)=>'BETA19:'+createHash('sha256').update(endpoint).digest('hex');
const aad=(actor:string,reference:string)=>Buffer.from('di-beta-push-v1:'+actor+':'+reference);
export function sealPush(c:PushConfig,actor:string,endpoint:string):Buffer{
 if(pushEndpoint(endpoint)!==endpoint)throw Error('Destino no admitido');const nonce=randomBytes(12),cipher=createCipheriv('aes-256-gcm',c.storage,nonce);cipher.setAAD(aad(actor,pushReference(endpoint)));const bytes=Buffer.concat([cipher.update(endpoint,'utf8'),cipher.final()]);return Buffer.concat([nonce,cipher.getAuthTag(),bytes]);
}
export function openPush(c:PushConfig,actor:string,reference:string,bytes:Buffer):string|null{
 if(!Buffer.isBuffer(bytes)||bytes.length<29||bytes.length>2076||!/^BETA19:[a-f0-9]{64}$/.test(reference))return null;
 try{const decipher=createDecipheriv('aes-256-gcm',c.storage,bytes.subarray(0,12));decipher.setAAD(aad(actor,reference));decipher.setAuthTag(bytes.subarray(12,28));const endpoint=Buffer.concat([decipher.update(bytes.subarray(28)),decipher.final()]).toString('utf8');return pushEndpoint(endpoint)===endpoint&&pushReference(endpoint)===reference?endpoint:null;}catch{return null;}
}
export function vapid(c:PushConfig,endpoint:string,now=Date.now()):string{
 if(pushEndpoint(endpoint)!==endpoint)throw Error('Destino no admitido');const encode=(o:object)=>Buffer.from(JSON.stringify(o)).toString('base64url');const data=encode({typ:'JWT',alg:'ES256'})+'.'+encode({aud:new URL(endpoint).origin,exp:Math.floor(now/1000)+300,sub:c.subject});const signature=sign('sha256',Buffer.from(data),{key:c.key,dsaEncoding:'ieee-p1363'}).toString('base64url');return `vapid t=${data}.${signature}, k=${c.publicKey}`;
}
export async function sendPush(c:PushConfig,endpoint:string,transport:typeof fetch=fetch):Promise<PushResult>{
 if(pushEndpoint(endpoint)!==endpoint)return {estado:'FALLIDO',codigo:'DESTINO_NO_VIGENTE'};
 // RFC 8030 / RFC 8292: empty push, no payload or confidential context; SW shows generic notice.
 try{const r=await transport(endpoint,{method:'POST',redirect:'error',headers:{Authorization:vapid(c,endpoint),TTL:'60',Urgency:'normal'},signal:AbortSignal.timeout(8000)});
 if(r.status===201||r.status===202)return {estado:'ACEPTADO',codigo:'PROVEEDOR_ACEPTO'};if(r.status===404||r.status===410)return {estado:'FALLIDO',codigo:'DESTINO_EXPIRADO'};if(r.status===429)return {estado:'FALLIDO',codigo:'LIMITADO_429'};if([400,401,403,413].includes(r.status))return {estado:'FALLIDO',codigo:'RECHAZADO'};return {estado:'INDETERMINADO',codigo:'RESULTADO_INCIERTO'};
 }catch{return {estado:'INDETERMINADO',codigo:'RESULTADO_INCIERTO'};}
}
