// Solo desde el lanzador aislado. No crea ni modifica registros institucionales.
const permission='CU24_BUSCAR_INFORMACION_BETA';
const check=(ok,code)=>{if(!ok)throw Object.assign(Error('Comprobación C2 A06 fallida'),{code});};
const qs=o=>'busqueda?'+new URLSearchParams(o);
const scopes=['correspondencia','especial','tramite','docentes','profesionales','poa','actividad','eventos','ambientes','titulacion','investigacion','publicaciones'];
export async function runSearch({call,binary,credentials,directorCredentials}){
 await call('busqueda/catalogo','GET',undefined,undefined,401);let token;const others=[];
 try{
  const auth=await call('cuenta/sesion','POST',undefined,directorCredentials);token=auth.token;check(auth.perfil.roles.includes('DIRECTOR')&&auth.perfil.permisos.includes(permission),'A06_DIRECTOR');
  const catalog=await call('busqueda/catalogo','GET',token);check(catalog.semantica===false&&catalog.contenidoDocumentalIndexado===false&&scopes.every(k=>catalog.ambitos.some(x=>x.id===k&&x.documentos)),'A06_CATALOGO');
  for(const k of scopes){const r=await call(qs({ambito:k,clase:'todos'}),'GET',token);check(r.resultados.length<=25&&r.resultados.every(x=>x.ambito===k&&typeof x.id==='string')&&!r.semantica&&!r.contenidoDocumentalIndexado,'A06_AMBITO_'+k);}
  const cases=await call(qs({ambito:'especial',clase:'registro',estado:'ACEPTADO'}),'GET',token);const caseRow=cases.resultados.find(x=>x.periodo);check(caseRow&&catalog.periodos.some(x=>x.id===caseRow.periodo),'A06_PERIODO_CASO');const filtered=await call(qs({ambito:'especial',clase:'registro',estado:'ACEPTADO',periodo:caseRow.periodo}),'GET',token);check(filtered.resultados.some(x=>x.id===caseRow.id)&&filtered.resultados.every(x=>x.estado==='ACEPTADO'&&x.periodo===caseRow.periodo),'A06_FILTRO_PERIODO');
  const term='Persona Ficticia Titulacion';const found=await call(qs({ambito:'titulacion',q:term,clase:'registro',gestion:'2025',estado:'TITULADO',modalidad:'PRESENCIAL'}),'GET',token);const grad=found.resultados.find(x=>x.titulo===term);check(grad?.coincidencia==='DIRECTA'&&grad.estado==='TITULADO'&&grad.fechaAlterna==='2025-03-10','A06_REGISTRO');
  const source=await call('busqueda/titulacion/'+grad.id,'GET',token);check(source.fuente.id===grad.id&&source.rutaDescarga===null,'A06_FUENTE');
  const documents=await call(qs({ambito:'titulacion',q:'constancia-c2a05.pdf',clase:'documento'}),'GET',token);const digital=documents.resultados.find(x=>x.id===grad.id&&x.descargable);check(digital&&digital.archivo&&digital.soporte==='DIGITAL','A06_METADATOS');
  const d=await call('busqueda/titulacion/'+grad.id+'?archivo='+digital.archivo,'GET',token);check(d.rutaDescarga==='antecedentes/titulacion/'+grad.id+'/archivos/'+digital.archivo&&d.contenidoDocumentalIndexado===false,'A06_VINCULO');
  const original=await binary(d.rutaDescarga,'GET',token,200);check(original.subarray(0,5).toString()==='%PDF-','A06_ORIGINAL');
  const hist=await call(qs({ambito:'titulacion',q:'Persona Ficticia Historica',clase:'registro'}),'GET',token);check(hist.resultados.length>0,'A06_HISTORICO');await call('busqueda/titulacion/'+hist.resultados[0].id+'?archivo='+digital.archivo,'GET',token,undefined,404);
  const global=await call(qs({q:'C2A05-FICTICIO',ambito:'todos'}),'GET',token);check(global.resultados.length>0&&global.resultados.every(x=>scopes.includes(x.ambito)),'A06_GLOBAL');
  const lexical=await call(qs({ambito:'investigacion',q:'ficticia investigación',clase:'registro',gestion:'2024',fechaBase:'REALIZACION'}),'GET',token);check(lexical.resultados.some(x=>x.titulo.includes('C2A05-FICTICIO')&&x.coincidencia==='LEXICAL'),'A06_LEXICAL');
  const noDate=await call(qs({ambito:'investigacion',q:'C2A05-FICTICIO',clase:'registro',gestion:'2024',fechaBase:'PUBLICACION'}),'GET',token);check(!noDate.resultados.length,'A06_FECHA_NO_INFERIDA');
  const empty=await call(qs({ambito:'titulacion',q:"' OR 1=1 -- zzsincoincidenciaszz",clase:'registro'}),'GET',token);check(!empty.resultados.length,'A06_TEXTO_LITERAL');
  for(const invalid of [{ambito:'todos'},{ambito:'investigacion',gestion:'2024'},{ambito:'poa',desde:'2024-01-01'},{ambito:'titulacion',estado:'ACEPTADO'},{ambito:'titulacion',desde:'2025-02-30'},{ambito:'cuentas'}])await call(qs(invalid),'GET',token,undefined,400);
  let denied=false;for(const c of credentials){const other=await call('cuenta/sesion','POST',undefined,c);others.push(other.token);if(!other.perfil.permisos.includes(permission)){denied=true;await call('busqueda/catalogo','GET',other.token,undefined,403);await call(qs({ambito:'titulacion',q:term}),'GET',other.token,undefined,403);await call('busqueda/titulacion/'+grad.id+'?archivo='+digital.archivo,'GET',other.token,undefined,403);break;}}check(denied,'A06_CUENTA_SIN_PERMISO_REQUERIDA');
  const audit=await call('cuenta/auditoria?modulo=M04&accion=ABRIR_FUENTE_BUSQUEDA','GET',token);check(Array.isArray(audit.eventos)&&audit.eventos.some(e=>e.accion==='ABRIR_FUENTE_BUSQUEDA'),'A06_AUDITORIA');
  console.log('BUSQUEDA C2 A06 OK: 12 ámbitos, filtros, coincidencias directas y lexicales, fuentes, permisos, originales y auditoría comprobados; sin modificar registros institucionales.');
 }finally{for(const t of [token,...others].filter(Boolean))await call('cuenta/salir','POST',t).catch(()=>{});}
}
