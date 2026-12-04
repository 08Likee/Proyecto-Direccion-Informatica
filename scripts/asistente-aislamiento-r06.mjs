// Guarded acceptance runner only. Two real authorized accounts and a denied account.
// No role grants, credentials changes, direct SQL writes or external provider calls.
const permiso='CU31_USAR_ASISTENTE_BETA';
const check=(ok,code)=>{if(!ok)throw Object.assign(Error('Comprobación R06 fallida'),{code});};
export async function runAssistantIsolation({call,credentials,directorCredentials}){
 const sessions=[];const base='asistente/conversaciones';
 try{
  const login=async(c)=>{const s=await call('cuenta/sesion','POST',undefined,c);check(typeof s.token==='string'&&typeof s.perfil?.id==='string'&&Array.isArray(s.perfil.permisos),'R06_SESION');sessions.push(s);return s;};
  const a=await login(directorCredentials);check(a.perfil.roles.includes('DIRECTOR')&&a.perfil.permisos.includes(permiso),'R06_DIRECTOR');
  let b,denied;for(const c of credentials){check(/^b24-personal-[1-6]@example\.invalid$/.test(c.correo),'R06_FICTICIO');const s=await login(c);if(s.perfil.id===a.perfil.id)continue;if(s.perfil.permisos.includes(permiso))b??=s;else denied??=s;if(b&&denied)break;}
  check(b&&denied,'R06_REQUIERE_DOS_AUTORIZADOS_Y_UN_DENEGADO');
  for(const s of [a,b]){const c=await call('asistente/catalogo','GET',s.token);check(c.generalGroq===false&&c.vozGroq===false&&!c.generalLocal,'R06_PROVEEDOR_DESACTIVADO');}
  await call('asistente/catalogo','GET',denied.token,undefined,403);await call(base,'GET',denied.token,undefined,403);
  const ca=await call(base,'POST',a.token,{},201),cb=await call(base,'POST',b.token,{},201);check(ca.id!==cb.id&&ca.version===0&&cb.version===0,'R06_CONVERSACIONES');
  const body=(texto)=>({modo:'OPERACION',texto,idioma:'es',version:0,confirmar:true});
  for(const [own,other,s,o] of [[ca,cb,a,b],[cb,ca,b,a]]){
   const text='C2R06 FICTICIO - prueba de titularidad '+own.id;
   const result=await call(base+'/'+own.id+'/mensajes','POST',s.token,body(text),201);check(result.version===2&&result.mensajes[1].emisor==='SISTEMA','R06_TURNO');
   const detail=await call(base+'/'+own.id,'GET',s.token);check(detail.mensajes.length===2&&detail.mensajes[0].texto===text,'R06_HISTORIAL');
   const list=await call(base+'?pagina=1','GET',s.token);check(list.conversaciones.some(x=>x.id===own.id)&&!list.conversaciones.some(x=>x.id===other.id),'R06_LISTA_PROPIA');
   await call(base+'/'+own.id,'GET',o.token,undefined,404);await call(base+'/'+own.id+'/mensajes','POST',o.token,body('C2R06 FICTICIO ajeno'),404);
   await call(base+'/'+own.id,'GET',denied.token,undefined,403);
  }
  console.log('AISLAMIENTO C2 R06 OK: dos cuentas autorizadas, una denegada, historial propio, acceso cruzado denegado y proveedor desactivado.');
 }finally{for(const s of sessions)await call('cuenta/salir','POST',s.token).catch(()=>{});}
}
