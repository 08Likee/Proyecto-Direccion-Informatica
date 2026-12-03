const validId=(v:unknown):v is string=>typeof v==='string'&&/^[1-9][0-9]{0,18}$/.test(v)&&BigInt(v)<=9223372036854775807n;
const revision=(v:unknown):v is number=>typeof v==='number'&&Number.isSafeInteger(v)&&v>=1&&v<2147483647;
export const RESULT_TYPES=['CASO_ESPECIAL','CAMBIO_CARRERA','CARRERA_PARALELA','CAMBIO_RESIDENCIA','EXENCION'] as const;
export type Scope={tipo:string;periodo:string;modalidad:string};
export type Candidate={id:string;registro:string};
export const MAX_RESULTS=200;
const object=(v:unknown):v is Record<string,unknown>=>!!v&&typeof v==='object'&&!Array.isArray(v);
const exact=(v:unknown,keys:string[]):v is Record<string,unknown>=>object(v)&&Object.keys(v).length===keys.length&&keys.every(k=>Object.hasOwn(v,k));
export function scope(v:unknown):Scope|null{if(!exact(v,['tipo','periodo','modalidad'])||typeof v.tipo!=='string'||!(RESULT_TYPES as readonly string[]).includes(v.tipo)||!validId(v.periodo)||typeof v.modalidad!=='string'||!['PRESENCIAL','VIRTUAL','AMBAS'].includes(v.modalidad))return null;return {tipo:v.tipo,periodo:v.periodo,modalidad:v.modalidad};}
export function resultRead(s:Scope){return s.tipo==='CASO_ESPECIAL'?'SOL_CASOS_CONSULTAR_BETA':'SOL_TRAMITES_CONSULTAR_BETA';}
const registration=(v:unknown):v is string=>typeof v==='string'&&v===v.trim()&&v.length>0&&[...v].length<=50&&!/[\p{Cc}\p{Cf}]/u.test(v);
export function selection(v:unknown):Candidate[]|null{if(!Array.isArray(v)||!v.length||v.length>MAX_RESULTS)return null;const rows:Candidate[]=[];const ids=new Set<string>();for(const r of v){if(!exact(r,['id','registro'])||!validId(r.id)||!registration(r.registro)||ids.has(r.id))return null;ids.add(r.id);rows.push({id:r.id,registro:r.registro});}return rows.sort((a,b)=>BigInt(a.id)<BigInt(b.id)?-1:BigInt(a.id)>BigInt(b.id)?1:0);}
export function resultDraft(v:unknown){if(!exact(v,['alcance','seleccion','confirmado'])||v.confirmado!==true)return null;const s=scope(v.alcance),rows=selection(v.seleccion);return s&&rows?{alcance:s,seleccion:rows}:null;}
export function sameSelection(a:Candidate[],b:Candidate[]){const x=selection(a),y=selection(b);return !!x&&!!y&&JSON.stringify(x)===JSON.stringify(y);}
export function resultApproval(v:unknown){return exact(v,['revision','confirmado','cierreConfirmado','camposConfirmados'])&&revision(v.revision)&&v.confirmado===true&&v.cierreConfirmado===true&&v.camposConfirmados===true?{revision:v.revision}:null;}
// No nombres, identificadores internos, cartas, fundamentos ni datos introducidos libremente.
export function representation(rows:Candidate[]){const safe=selection(rows);if(!safe)throw Error('Selección inválida');return 'Registros universitarios aceptados y autorizados:\n'+[...new Set(safe.map(r=>r.registro))].sort().join('\n')+'\n\nLa ausencia de una persona en este listado no demuestra rechazo.';}
export function resultPolicy(value=process.env.BETA_PUBLICAR_REGISTRO_UNIVERSITARIO){return value==='1';}

export function resultCorrection(v:unknown){if(!exact(v,['revision','seleccion','confirmado'])||!revision(v.revision)||v.confirmado!==true)return null;const rows=selection(v.seleccion);return rows?{revision:v.revision,seleccion:rows}:null;}
