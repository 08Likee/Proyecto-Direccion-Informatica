// Guarded launcher only. Synthetic year is clearly marked and not reused.
import {randomUUID} from 'node:crypto';
import {fixturePdf} from './datos-aceptacion-beta.mjs';
const check=(ok,code)=>{if(!ok)throw Object.assign(Error('Comprobación POA C2 A03 fallida'),{code});};
const sleep=ms=>new Promise(r=>setTimeout(r,ms));
const permissions=['CU10_CONSULTAR_POA_BETA','CU10_GESTIONAR_POA_BETA','CU10_EVIDENCIAS_POA_BETA','CU10_PRESUPUESTO_POA_BETA','AVISOS_PROPIOS_BETA'];
export async function runPoa({call,binary,credentials,directorCredentials}){
 await call('poa','GET',undefined,undefined,401);let token;const others=[];const tag='C2A03 FICTICIO '+randomUUID();
 try{
  const auth=await call('cuenta/sesion','POST',undefined,directorCredentials);token=auth.token;check(auth.perfil.roles.includes('DIRECTOR')&&permissions.every(p=>auth.perfil.permisos.includes(p)),'POA_PERMISOS');
  let gestion;for(let y=1900;y>=1880;y--){const r=await call('poa?gestion='+y,'GET',token);if(!r.planes.length){gestion=y;break;}}check(gestion,'POA_GESTION_SINTETICA_AGOTADA');
  const pdf=fixturePdf('POA FICTICIO C2A03',[tag,'Sin validez institucional','Referencia: 1234.50 BOB']);
  const upload=(body,bytes,name)=>({headers:{'x-beta-nombre':encodeURIComponent(name),'x-beta-datos':encodeURIComponent(JSON.stringify(body)),'x-beta-confirmado':'true'},bytes});
  const payload={gestion,codigo:tag,presupuesto:[{concepto:'Referencia ficticia',importe:'1234.50',moneda:'BOB'}],fuente:null,confirmado:true};
  const plan=await binary('poa/alta-digital','POST',token,201,upload(payload,pdf,'POA-C2A03.pdf'));const path='poa/'+plan.id;
  await binary('poa/alta-digital','POST',token,409,upload(payload,pdf,'POA-duplicado-C2A03.pdf'));
  const budget=await call(path+'/presupuesto','GET',token);check(budget.referencias.length===1&&budget.referencias[0].importe==='1234.50'&&budget.referencias[0].moneda==='BOB','POA_PRESUPUESTO_EXACTO');
  const source=(await call(path+'/fuente','GET',token)).fuente;check(source&&source.descargable&&(await binary(path+'/fuente/'+source.id,'GET',token,200)).equals(pdf),'POA_ORIGINAL');
  for(const cred of credentials){const other=await call('cuenta/sesion','POST',undefined,cred);others.push(other.token);const p=other.perfil.permisos;const canRead=p.includes(permissions[0]);const view=await call(path,'GET',other.token,undefined,canRead?200:403);if(canRead)check(!JSON.stringify(view).includes('1234.50')&&!Object.hasOwn(view,'referencias'),'POA_PROYECCION');if(!canRead||!p.includes(permissions[3])){await call(path+'/presupuesto','GET',other.token,undefined,403);await binary(path+'/fuente/'+source.id,'GET',other.token,403);}else if(!p.includes(permissions[2]))await binary(path+'/fuente/'+source.id,'GET',other.token,403);if(!other.perfil.roles.includes('DIRECTOR'))await call('poa/responsables','GET',other.token,undefined,403);await call('cuenta/salir','POST',other.token);others.pop();}
  const d=await call(path,'GET',token);const data={identificacion:tag,descripcion:'Actividad ficticia de aceptación',inicio:`${gestion}-01-10`,fin:`${gestion}-01-20`,estadoInicial:'PENDIENTE',responsable:auth.perfil.id,externo:null};
  const create={datos:data,version:d.version,motivo:null,confirmado:true};await call(path+'/actividades','POST',token,{...create,datos:{...data,fin:`${gestion+1}-01-20`}},400);
  const act=await call(path+'/actividades','POST',token,create,201);const ap=path+'/actividades/'+act.id;
  await call(path+'/actividades','POST',token,create,409);let detail=await call(ap,'GET',token);
  const correction={datos:{...data,descripcion:'Actividad ficticia rectificada'},version:detail.version,motivo:'Rectificación de prueba',confirmado:true};await call(ap+'/rectificar','POST',token,correction,201);await call(ap+'/rectificar','POST',token,correction,409);detail=await call(ap,'GET',token);
  const follow={estado:'EJECUTADO',inicioReal:`${gestion}-01-10`,finReal:`${gestion}-01-21`,version:detail.version,evidencia:null,confirmado:true,discrepanciaRevisada:false};await call(ap+'/seguimientos','POST',token,follow,409);
  const evidence=fixturePdf('EVIDENCIA FICTICIA C2A03',[tag,'Sin validez institucional']);const confirmed={...follow,discrepanciaRevisada:true};const first=await binary(ap+'/seguimientos/digital','POST',token,201,upload(confirmed,evidence,'evidencia-C2A03.pdf'));check(first.estado==='EJECUTADO'&&first.discrepancia===true,'POA_DISCREPANCIA');await call(ap+'/seguimientos','POST',token,confirmed,409);
  detail=await call(ap,'GET',token);const e=(await call(ap+'/evidencias','GET',token)).archivos[0];check(e.seguimiento===first.id&&(await binary(ap+'/evidencias/'+e.id,'GET',token,200)).equals(evidence),'POA_EVIDENCIA');await binary(ap+'/evidencias/'+source.id,'GET',token,404);await binary(path+'/fuente/'+e.id,'GET',token,404);
  await call(ap+'/seguimientos','POST',token,{...confirmed,version:detail.version,evidencia:{nombre:'Acta ficticia',referencia:'Expediente de prueba '+tag}},201);detail=await call(ap,'GET',token);check(detail.actividad.estado==='EJECUTADO'&&detail.seguimientos.length===2&&detail.historia.some(h=>h.accion==='CORREGIR_ACTIVIDAD_POA'),'POA_HISTORIAL');
  const e2=await call(ap+'/evidencias','GET',token);check(e2.archivos.length===2&&e2.archivos.some(x=>x.soporte==='FISICO'),'POA_RESPALDO_FISICO');
  const filtered=await call(path+'?estado=EJECUTADO&desde='+gestion+'-01-01&hasta='+gestion+'-01-31','GET',token);check(filtered.actividades.some(x=>x.id===act.id),'POA_FILTRO');const empty=await call(path+'?estado=PENDIENTE','GET',token);check(!empty.actividades.some(x=>x.id===act.id),'POA_ESTADO_VIGENTE');const unchanged=await call(path+'/presupuesto','GET',token);check(JSON.stringify(unchanged)===JSON.stringify(budget),'POA_PRESUPUESTO_INALTERADO');
  let notice;for(let i=0;i<12&&!notice;i++){const n=await call('servicios/avisos?filtro=todos&pagina=1','GET',token);notice=n.registros.find(x=>x.categoria==='poa'&&x.recurso===plan.id&&x.tipo==='REGISTRAR_SEGUIMIENTO_POA');if(!notice)await sleep(3000);}check(notice,'POA_AVISO_INTERNO');await call('servicios/avisos/'+notice.id,'PATCH',token,{leido:true},200);
  console.log(`POA C2 A03 OK: gestión ficticia ${gestion}, plan ${plan.id}, actividad ${act.id}; fuente, presupuesto, seguimiento, evidencias, historial, filtros y aviso interno comprobados.`);
 }finally{for(const t of others)await call('cuenta/salir','POST',t).catch(()=>{});if(token)await call('cuenta/salir','POST',token);}
}
