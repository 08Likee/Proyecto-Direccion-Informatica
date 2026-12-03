import {generateKeyPairSync,randomBytes} from 'node:crypto';
// Salida local deliberada: copiar a .env ignorado por Git. No compartir ni registrar.
const {privateKey}=generateKeyPairSync('ec',{namedCurve:'prime256v1'});
console.log('DI_BETA_PUSH_VAPID_PRIVATE='+privateKey.export({format:'der',type:'pkcs8'}).toString('base64url'));
console.log('DI_BETA_PUSH_STORAGE_KEY='+randomBytes(32).toString('base64url'));
