// Validate the actual production graph, not the number of source-level dynamic imports.
import { readFileSync, lstatSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
export const LIMIT_BYTES=500_000;
const required=['Access','AssistantChat','InstitutionalImport','InstitutionalSearch','AcademicRecords','InstitutionalEvents','AnnualPlan','FacultyRequests','ProfessionalProfiles','AccountAdministration','RolesPanel','AuditPanel','StudentRequests','Correspondence','InstitutionalPanels','TransferPanel','ProfilePhoto'];
export function inspectBundle(manifest,sizeOf){
 const entries=Object.entries(manifest);const roots=entries.filter(([,x])=>x.isEntry);
 if(roots.length!==1)throw Error('Se requiere una entrada principal');
 const root=roots[0][0];const closure=(start,all=false)=>{const visited=new Set(),walk=k=>{if(visited.has(k))return;if(!Object.hasOwn(manifest,k))throw Error('Dependencia de manifiesto ausente');visited.add(k);for(const d of manifest[k].imports??[])walk(d);if(all)for(const d of manifest[k].dynamicImports??[])walk(d);};walk(start);return visited;};
 const initial=closure(root),reachable=closure(root,true);const files=new Map();for(const [,v] of entries){if(typeof v.file!=='string'||!/^assets\/[A-Za-z0-9_.-]+\.(?:js|mjs|css|png|jpg|jpeg|webp|svg|woff2?)$/.test(v.file)){if(typeof v.file==='string'&&!/\.(?:js|mjs)$/.test(v.file))continue;throw Error('Ruta JS de manifiesto inválida');}if(/\.(?:js|mjs)$/.test(v.file)){const bytes=sizeOf(v.file);if(!Number.isSafeInteger(bytes)||bytes<=0)throw Error('Tamaño de chunk inválido');files.set(v.file,bytes);}}
 // The graph, not an optional manifest flag or a particular facade spelling,
 // determines whether a chunk is reached by a dynamic import.
 const dynamicFiles=new Set([...reachable].flatMap(k=>(manifest[k].dynamicImports??[]).map(d=>manifest[d].file)));
 const initialFileSet=new Set([...initial].map(k=>manifest[k].file));
 const sourceName=(value,name)=>typeof value==='string'&&value.replaceAll('\\','/').split(/[?#]/,1)[0].split('/').at(-1)===name+'.tsx';
 const modules=required.map(name=>{
  const sources=entries.filter(([k,v])=>sourceName(k,name)||sourceName(v.src,name));
  // Rollup can name a chunk without a source facade. Require both the exact
  // emitted name and the corresponding hashed JS filename for that fallback.
  const named=entries.filter(([,v])=>v.name===name&&new RegExp('^assets/'+name+'-[A-Za-z0-9_-]+\\.(?:js|mjs)$').test(v.file));
  const matches=sources.length?sources:named;
  const candidates=new Set(matches.map(([,v])=>v.file));
  if(candidates.size!==1)throw Error('Módulo diferido '+(candidates.size?'ambiguo: ':'ausente: ')+name);
  const [file]=candidates;
  if(initialFileSet.has(file))throw Error('Módulo incluido en carga inicial: '+name);
  if(!dynamicFiles.has(file)||!matches.some(([k])=>reachable.has(k))||!files.has(file))throw Error('Módulo sin entrada dinámica alcanzable: '+name);
  return {modulo:name,bytes:files.get(file)};
 });

 const initialFiles=[...new Set([...initial].map(k=>manifest[k].file))].filter(f=>files.has(f));const total=initialFiles.reduce((n,f)=>n+files.get(f),0);const largest=Math.max(...files.values());
 if(largest>LIMIT_BYTES||total>LIMIT_BYTES)throw Error('Se excede el presupuesto de 500 kB en carga inicial o chunk');
 return {entradaBytes:total,mayorChunkBytes:largest,chunksJS:files.size,limiteBytes:LIMIT_BYTES,modulosDiferidos:modules};
}
if(process.argv[1]&&resolve(process.argv[1])===fileURLToPath(import.meta.url)){
 try{const root=resolve(dirname(fileURLToPath(import.meta.url)),'../frontend/dist');const manifest=JSON.parse(readFileSync(join(root,'.vite','manifest.json'),'utf8'));const evidence=inspectBundle(manifest,file=>{const s=lstatSync(join(root,file));if(!s.isFile()||s.isSymbolicLink())throw Error('Chunk inválido');return s.size;});console.log(JSON.stringify(evidence,null,2));console.log('BUNDLE C2 A10 OK');}catch(e){console.error('Verificación de bundle fallida: '+e.message);process.exitCode=1;}
}
