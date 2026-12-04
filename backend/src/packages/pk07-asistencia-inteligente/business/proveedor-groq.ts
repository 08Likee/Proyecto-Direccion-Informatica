import {HttpException} from '@nestjs/common';
import {mensajeValido} from './asistente.model';
import type {Idioma} from './asistente.model';
export const GROQ_CHAT='https://api.groq.com/openai/v1/chat/completions';
export const GROQ_AUDIO='https://api.groq.com/openai/v1/audio/transcriptions';
export const GROQ_MODEL='openai/gpt-oss-20b', GROQ_WHISPER='whisper-large-v3-turbo';
export const MAX_AUDIO=2_000_000;
// Operator attestation, not a billing API: only a dedicated Free organization without payment method.
export function groqKey(env:NodeJS.ProcessEnv){const k=env.DI_BETA_GROQ_KEY;return env.DI_BETA_GROQ_FREE==='1'&&env.DI_BETA_GROQ_SYNTHETIC==='1'&&typeof k==='string'&&/^gsk_[A-Za-z0-9_-]{20,200}$/.test(k)?k:null;}
export function audioValido(b:unknown):b is Buffer{return Buffer.isBuffer(b)&&b.length>=16&&b.length<=MAX_AUDIO&&b.subarray(0,4).equals(Buffer.from([0x1a,0x45,0xdf,0xa3]));}
const unavailable=()=>new HttpException('Proveedor de prueba no disponible',503);
const limited=()=>new HttpException('Límite temporal de IA de prueba; no se reintentó',429);
// Process-local protective ceiling, not a guarantee of the provider's organization quota.
export class GroqPilot{
 private active=false;private blockedUntil=0;private attempts:{at:number;kind:'chat'|'audio'}[]=[];
 disponible(){return groqKey(process.env)!==null;}
 private async call(kind:'chat'|'audio',body:BodyInit,contentType?:string){
  const key=groqKey(process.env);if(!key)throw unavailable();const now=Date.now();this.attempts=this.attempts.filter(v=>now-v.at<86400000);const same=this.attempts.filter(v=>v.kind===kind);
  if(this.active||now<this.blockedUntil||same.length>=100||same.filter(v=>now-v.at<60000).length>=5)throw limited();
  this.active=true;this.attempts.push({at:now,kind});
  try{const r=await fetch(kind==='chat'?GROQ_CHAT:GROQ_AUDIO,{method:'POST',redirect:'error',cache:'no-store',signal:AbortSignal.timeout(25000),headers:{Authorization:'Bearer '+key,...(contentType?{'Content-Type':contentType}:{})},body});
   if(!r.ok||!r.body){await r.body?.cancel();if(r.status===429){const seconds=Number(r.headers.get('retry-after'));this.blockedUntil=Date.now()+1000*(Number.isFinite(seconds)&&seconds>0?Math.min(seconds,86400):60);throw limited();}throw unavailable();}
   const reader=r.body.getReader();let size=0;const chunks:Uint8Array[]=[];try{for(;;){const x=await reader.read();if(x.done)break;size+=x.value.byteLength;if(size>65536){await reader.cancel();throw unavailable();}chunks.push(x.value);}}finally{reader.releaseLock();}
   return JSON.parse(Buffer.concat(chunks).toString('utf8'));
  }catch(e){if(e instanceof HttpException)throw e;throw unavailable();}finally{this.active=false;}
 }
 async responder(texto:string,idioma:Idioma){if(!mensajeValido(texto))throw unavailable();const data=await this.call('chat',JSON.stringify({model:GROQ_MODEL,stream:false,max_completion_tokens:1000,reasoning_effort:'low',messages:[{role:'system',content:idioma==='es'?'Responde en español, solo conocimiento general. No tienes acceso a registros institucionales, herramientas ni web. Reconoce incertidumbre; no inventes fuentes. Organiza las respuestas con Markdown sencillo: títulos, listas, negritas, tablas y ejemplos cuando sean útiles. Tablas de hasta cuatro columnas, todas las filas con igual cantidad de celdas; escapa las barras verticales o usa código en línea dentro de celdas. No incluyas diagramas dentro de tablas. Para una relación simple usa un bloque de código con la etiqueta exacta diagram con una sola línea Clase A | relación | Clase B; para otros diagramas usa código textual; no generes HTML ni enlaces activos.':'Answer in English, general knowledge only. No institutional access, tools or web. Acknowledge uncertainty; do not invent sources. Organize answers with simple Markdown: headings, lists, bold, tables and examples when useful. Tables up to four columns, equal number of cells per row; escape pipes or use inline code inside cells. Do not put diagrams inside tables. For one simple relationship use a code block labeled exactly diagram with one line Class A | relationship | Class B; use text code blocks for other diagrams; no HTML or active links.'},{role:'user',content:texto}]}),'application/json');const c=data?.choices?.[0];if(data?.model!==GROQ_MODEL||c?.finish_reason!=='stop'||c?.message?.role!=='assistant'||c?.message?.tool_calls?.length||c?.message?.function_call||!mensajeValido(c?.message?.content,8000))throw unavailable();return {modelo:'groq:'+GROQ_MODEL,texto:(idioma==='es'?'Respuesta generada por IA externa; puede contener errores y no verifica datos actuales.\n\n':'External AI response; may contain errors and does not verify current facts.\n\n')+c.message.content};}
 async transcribir(bytes:Buffer,idioma:Idioma){if(!audioValido(bytes))throw unavailable();const form=new FormData();form.set('file',new Blob([new Uint8Array(bytes)],{type:'audio/webm'}),'captura.webm');form.set('model',GROQ_WHISPER);form.set('language',idioma);form.set('response_format','json');const data=await this.call('audio',form);const texto=typeof data?.text==='string'?data.text.trim():'';if(!mensajeValido(texto))throw unavailable();return {texto};}
}
