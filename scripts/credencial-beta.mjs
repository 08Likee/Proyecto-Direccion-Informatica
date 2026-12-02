// Solo para generar una credencial aleatoria de una cuenta de prueba ficticia.
import { randomBytes } from 'node:crypto';
import { crearHash } from '../backend/src/packages/pk01-usuarios-seguridad/business/access.model.ts';
const password=randomBytes(24).toString('base64url')+'Aa1!';
console.log('Contraseña ficticia (solo prueba local; no compartir): '+password);
console.log('Hash para la semilla ficticia: '+await crearHash(password));
