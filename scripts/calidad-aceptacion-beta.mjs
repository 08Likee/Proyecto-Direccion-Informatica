// Local API benchmark, no external network or business writes. Sessions and audit are real.
import { performance } from 'node:perf_hooks';
import { setTimeout as sleep } from 'node:timers/promises';
export function percentile95(values){
 if(!Array.isArray(values)||!values.length||values.some(v=>!Number.isFinite(v)||v<0))throw Error('Muestra invalida');
 return [...values].sort((a,b)=>a-b)[Math.ceil(values.length*.95)-1];
}
export function summarize(samples){
 const groups=new Map();for(const s of samples){if(!groups.has(s.operation))groups.set(s.operation,[]);groups.get(s.operation).push(s);}
 return [...groups].map(([operacion,rows])=>{const p95=percentile95(rows.map(r=>r.ms)),errores=rows.filter(r=>!r.ok).length;return {operacion,muestras:rows.length,errores,p95Ms:Math.round(p95*100)/100,maxMs:Math.round(Math.max(...rows.map(r=>r.ms))*100)/100,objetivoApiMs:2000,cumpleReferencia:errores===0&&p95<=2000};});
}
export function scenarioPlan(sessions,publicRows,internal,visitors,round,periods,baseline=publicRows){
 if(![4,10].includes(internal)||![0,100].includes(visitors)||sessions.length<internal||!publicRows.length)throw Error('Escenario no valido');
 const work=[];
 for(let i=0;i<internal;i++){
  const {token,perfil}=sessions[i];const cats=[['especial','SOL_CASOS_CONSULTAR_BETA'],['tramite','SOL_TRAMITES_CONSULTAR_BETA']].filter(([,p])=>perfil.permisos.includes(p));
  if(round%2===1&&cats.length){const [cat]=cats[(i+round)%cats.length];work.push({operation:'catalogo_'+cat,path:`solicitudes/${cat}/periodos`,token,validate:r=>Array.isArray(r)&&periods.every(p=>r.some(x=>x.id===p.id&&x.nombre===p.nombre))});}
  else work.push({operation:'perfil',path:'cuenta/perfil',token,validate:r=>r?.id===perfil.id});
 }
 for(let i=0;i<visitors;i++){
  const row=publicRows[(i+round)%publicRows.length];
  work.push((i+round)%2===0?{operation:'publicaciones_listado',path:'publicaciones',validate:r=>Array.isArray(r)&&r.length===baseline.length&&baseline.every((p,j)=>r[j]?.id===p.id&&r[j]?.titulo===p.titulo)}:{operation:'publicacion_detalle',path:`publicaciones/${row.id}`,validate:r=>r?.id===row.id});
 }
 return work;
}
export async function measureRound(call,work,clock=()=>performance.now()){
 return Promise.all(work.map(async item=>{const start=clock();let ok=false;try{ok=item.validate(await call(item.path,'GET',item.token))===true;}catch{}return {operation:item.operation,ms:Math.max(0,clock()-start),ok};}));
}
export async function runQuality({call,credentials,publicRows,periods,report,rounds=5,pause=sleep}){
 if(credentials.length!==6||!publicRows.length||!Array.isArray(periods)||periods.length!==6||!Number.isInteger(rounds)||rounds<1||rounds>10)throw Error('Precondicion de calidad');
 const sessions=[],scenarios=[];let cleanupErrors=0,anonymousProbes=0;
 try{
  for(let i=0;i<10;i++){
   const c=credentials[i%credentials.length],login=await call('cuenta/sesion','POST',undefined,c);
   if(typeof login?.token!=='string'||!login.token)throw Error('Sesion no emitida');
   sessions.push(login);
   if(login.perfil?.correo!==c.correo||!Array.isArray(login.perfil?.permisos)||typeof login.perfil.id!=='string'||sessions.slice(0,-1).some(s=>s.token===login.token))throw Error('Perfil de carga incorrecto');
  }
  // Explicit no-session probes, no request bodies and no user-supplied targets.
  for(const path of ['cuenta/perfil','cuenta/administracion','servicios/avisos','solicitudes/especial/periodos','solicitudes/tramite/periodos','correspondencia']){await call(path,'GET',undefined,undefined,401);anonymousProbes++;}
  const baseline=await call('publicaciones');
  if(!Array.isArray(baseline)||!baseline.length||!baseline.some(p=>publicRows.some(x=>x.id===p.id)))throw Error('Listado publico inicial no valido');
  for(const [internal,visitors] of [[4,0],[10,100]]){
   const start=performance.now(),samples=[];
   for(let round=0;round<rounds;round++){
    samples.push(...await measureRound(call,scenarioPlan(sessions,publicRows,internal,visitors,round,periods,baseline)));
    if(round+1<rounds)await pause(1000);
   }
   scenarios.push({sesionesInternas:internal,cuentasDistintas:Math.min(internal,credentials.length),visitantes:visitors,rondas:rounds,duracionMs:Math.round(performance.now()-start),resultados:summarize(samples)});
  }
 }finally{
  for(const {token} of sessions)try{await call('cuenta/salir','POST',token);await call('cuenta/perfil','GET',token,undefined,401);}catch{cleanupErrors++;}
  await report({fechaUtc:new Date().toISOString(),ambito:'API loopback 5433; no navegador, no transferencia, no escrituras de negocio, no garantia de produccion',sondasAnonimas:anonymousProbes,sesionesCreadas:sessions.length,erroresCierre:cleanupErrors,escenarios:scenarios});
 }
 if(cleanupErrors||scenarios.length!==2||scenarios.some(s=>s.resultados.some(r=>!r.cumpleReferencia)))throw Error('Medicion con errores o latencia superior a referencia');
}
