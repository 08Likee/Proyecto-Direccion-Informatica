import {useEffect,useRef,useState} from 'react';
// No fallback to cloud recognition. Only browsers exposing on-device recognition
// and reporting the chosen language as already available are offered capture.
type Recognition={processLocally:boolean;lang:string;continuous:boolean;interimResults:boolean;maxAlternatives:number;onresult:((e:{results:ArrayLike<{isFinal:boolean;0:{transcript:string}}>})=>void)|null;onerror:(()=>void)|null;onend:(()=>void)|null;start():void;stop():void;abort():void};
type Constructor={new():Recognition;available?:(options:{langs:string[];processLocally:true})=>Promise<string>};
const recognizer=()=> (window as unknown as {SpeechRecognition?:Constructor}).SpeechRecognition;
export function LocalVoiceControls({idioma,disabled,onText}:{idioma:'es'|'en';disabled:boolean;onText:(text:string)=>void}){
 const tr=(es:string,en:string)=>idioma==='es'?es:en;
 const [status,setStatus]=useState(''),[capturing,setCapturing]=useState(false),[checking,setChecking]=useState(false);
 const rec=useRef<Recognition|null>(null),generation=useRef(0),timer=useRef<ReturnType<typeof setTimeout>|null>(null);
 function clearTimer(){if(timer.current!==null){clearTimeout(timer.current);timer.current=null;}}
 function abort(){generation.current++;clearTimer();const r=rec.current;rec.current=null;if(r){r.onend=null;r.onerror=null;r.onresult=null;try{r.abort();}catch{/* not started */}}setCapturing(false);setChecking(false);}
 // Changing the language cancels both an in-flight availability check and a capture, restoring the controls.
 useEffect(()=>{abort();setStatus('');},[idioma]);
 useEffect(()=>{if(disabled)abort();},[disabled]);
 useEffect(()=>()=>{generation.current++;clearTimer();const r=rec.current;rec.current=null;if(r){r.onresult=null;r.onend=null;r.onerror=null;try{r.abort();}catch{/* closed */}}},[idioma]);
 async function start(){if(disabled||checking||capturing)return;abort();setStatus('');const C=recognizer(),lang=idioma==='es'?'es-BO':'en-US';if(!C||typeof C.available!=='function'){setStatus(tr('Transcripción local no disponible. Continuá por texto.','Local transcription unavailable. Continue by text.'));return;}
  const g=++generation.current;setChecking(true);try{const availability=await C.available({langs:[lang],processLocally:true});if(g!==generation.current)return;if(availability!=='available')throw Error('unavailable');const r=new C();if(!('processLocally' in r))throw Error('unavailable');r.processLocally=true;if(r.processLocally!==true)throw Error('unavailable');r.lang=lang;r.continuous=false;r.interimResults=false;r.maxAlternatives=1;rec.current=r;let transcript='';
   r.onresult=e=>{if(g!==generation.current||rec.current!==r)return;transcript=Array.from(e.results).filter(x=>x.isFinal).map(x=>x[0].transcript).join(' ').trim();};
   r.onerror=()=>{if(g!==generation.current||rec.current!==r)return;abort();setStatus(tr('No se obtuvo una transcripción local.','No local transcription obtained.'));};
   r.onend=()=>{if(g!==generation.current||rec.current!==r)return;rec.current=null;clearTimer();setCapturing(false);if(!transcript||transcript.length>4000){setStatus(tr('Transcripción vacía o demasiado extensa.','Empty or oversized transcription.'));return;}onText(transcript);setStatus(tr('Revisá y corregí la transcripción antes de enviar.','Review and correct the transcription before sending.'));};
   r.start();setCapturing(true);timer.current=setTimeout(()=>{if(rec.current===r){try{r.stop();}catch{abort();}}},30000);
  }catch{if(g===generation.current){abort();setStatus(tr('Transcripción local no disponible o micrófono denegado. No se usó un servicio remoto.','Local transcription unavailable or microphone denied. No remote fallback was used.'));}}finally{if(g===generation.current)setChecking(false);}
 }
 return <div className="assistant-voice"><button type="button" className="secondary assistant-icon" disabled={disabled||capturing||checking} onClick={()=>void start()} aria-label={tr('Iniciar voz local','Start local voice')} title={tr('Iniciar voz local','Start local voice')}><svg viewBox="0 0 24 24" width="20" height="20" fill="none" stroke="currentColor" strokeWidth="2" aria-hidden="true"><rect x="9" y="2" width="6" height="12" rx="3"/><path d="M5 10v2a7 7 0 0 0 14 0v-2M12 19v3m-4 0h8"/></svg></button>{(capturing||checking)&&<div className="assistant-voice-review"><p className="subtle">{tr('Reconocimiento local · máximo 30 segundos','On-device recognition · up to 30 seconds')}</p>{capturing&&<button type="button" className="secondary" onClick={()=>{try{rec.current?.stop();}catch{abort();}}}>{tr('Terminar captura','Finish recording')}</button>}<button type="button" className="secondary" onClick={()=>{abort();setStatus(tr('Captura cancelada.','Capture cancelled.'));}}>{tr('Cancelar','Cancel')}</button></div>}{status&&<p className="assistant-voice-status" role="status">{status}</p>}</div>;
}
export function vozLocalDisponible(idioma:'es'|'en'){if(!('speechSynthesis' in window)||typeof SpeechSynthesisUtterance==='undefined')return null;return window.speechSynthesis.getVoices().find(v=>v.localService&&v.lang.toLowerCase().startsWith(idioma+'-'))??null;}
export function pararVoz(){if('speechSynthesis' in window)window.speechSynthesis.cancel();}
