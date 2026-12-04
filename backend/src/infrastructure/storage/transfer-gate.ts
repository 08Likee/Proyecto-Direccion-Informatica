import type { IncomingMessage, ServerResponse } from 'node:http';

// Bound large buffered requests before the body parser. This is not authorization:
// controllers still revalidate the session and the operation-specific permissions.
export function createTransferGate(max: number, maxBytes: number) {
  if (!Number.isSafeInteger(max) || max < 1 || !Number.isSafeInteger(maxBytes) || maxBytes < 1) throw new Error('Límite de transferencia inválido');
  let active = 0;
  return (req: IncomingMessage, res: ServerResponse, next: () => void): void => {
    if (req.method !== 'POST' || req.headers['content-type']?.split(';')[0].trim().toLowerCase() !== 'application/octet-stream') { next(); return; }
    const reject = (status: number, message: string) => {
      res.statusCode = status;
      res.setHeader('Content-Type', 'application/json; charset=utf-8');
      res.setHeader('Cache-Control', 'no-store');
      // Do not keep the connection alive with an unconsumed request body.
      res.setHeader('Connection', 'close');
      res.end(JSON.stringify({statusCode:status,message}));
    };
    if (typeof req.headers.authorization !== 'string' || !/^Bearer [A-Za-z0-9_-]{43}$/.test(req.headers.authorization)) { reject(401,'Autenticación requerida'); return; }
    const length = req.headers['content-length'];
    let path='';try{path=decodeURIComponent((req.url??'').split('?')[0]);}catch{}
    const voice=/^\/api\/asistente\/conversaciones\/[^/]+\/voz\/transcribir\/?$/i.test(path);
    const limit=voice?Math.min(maxBytes,2_000_000):maxBytes;
    if ((voice&&length===undefined)||(length !== undefined && (!/^\d+$/.test(length) || Number(length) > limit))) { reject(413,'Archivo supera el límite permitido'); return; }
    if (req.headers['content-encoding'] && req.headers['content-encoding'] !== 'identity') { reject(415,'Codificación no admitida'); return; }
    if (active >= max) { res.setHeader('Retry-After','5'); reject(429,'Transferencias ocupadas; vuelva a intentar'); return; }
    active++;
    let released = false;
    const release = () => { if (!released) { released = true; active--; } };
    res.once('finish',release);
    res.once('close',release);
    try { next(); } catch (error) { release(); throw error; }
  };
}

// Match the actual buffered download routes (also HEAD, escaped identifiers and
// Express's default case-insensitive/trailing-slash routing). Separate quota from uploads.
export function isBufferedDownload(method: string|undefined, url: string|undefined): boolean {
  if (method !== 'GET' && method !== 'HEAD') return false;
  let path: string;
  try { path=decodeURIComponent((url??'').split('?')[0]); } catch { return false; }
  return /^\/api\/(?:asistente\/conversaciones\/[^/]+\/mensajes\/[^/]+\/documento\/[^/]+|importaciones\/[^/]+\/fuente|archivos\/[^/]+\/[^/]+\/[^/]+|(?:profesionales|docentes|eventos|ambientes\/solicitudes|antecedentes\/(?:titulacion|investigacion))\/[^/]+\/archivos\/[^/]+|poa\/[^/]+\/(?:fuente\/[^/]+|actividades\/[^/]+\/evidencias\/[^/]+)|(?:servicios\/)?publicaciones\/[^/]+\/adjuntos\/[^/]+|cuenta\/perfil\/fotografia)\/?$/i.test(path);
}
export function createDownloadGate(max: number) {
  if (!Number.isSafeInteger(max)||max<1) throw new Error('Límite de descarga inválido');
  let active=0;
  return (req:IncomingMessage,res:ServerResponse,next:()=>void):void=>{
    if(!isBufferedDownload(req.method,req.url)){next();return;}
    if(active>=max){res.statusCode=429;res.setHeader('Retry-After','5');res.setHeader('Content-Type','application/json; charset=utf-8');res.setHeader('Cache-Control','no-store');res.end(JSON.stringify({statusCode:429,message:'Descargas ocupadas; vuelva a intentar'}));return;}
    active++;let released=false;
    const release=()=>{if(!released){released=true;active--;}};
    res.once('finish',release);res.once('close',release);
    try{next();}catch(error){release();throw error;}
  };
}
