import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
const read=p=>readFileSync(new URL('../'+p,import.meta.url),'utf8');
const access=read('frontend/src/packages/pk01-usuarios-seguridad/Access.tsx');
const ui=read('frontend/src/packages/pk07-asistencia-inteligente/AssistantChat.tsx');
const css=read('frontend/src/design-system.css');

test('C2R05: un solo host privado diferido, fuera del límite por pantalla y vinculado a permisos de cuenta',()=>{
 assert.equal((access.match(/<AssistantChat\s/g)||[]).length,1);
 assert.match(access,/\(started\|\|history\)&&<div[^>]*assistant-host[^>]*><ModuleBoundary[^>]*><AssistantChat/);
 assert.match(access,/<\/ModuleBoundary>\s*\{canOpen\('assistantChat',perfil\)&&<AssistantHost key=\{JSON\.stringify\(\[perfil\.id,perfil\.roles\.slice\(\)\.sort\(\),perfil\.permisos\.slice\(\)\.sort\(\)\]\)\}/);
 assert.match(access,/if\(liveToken\.current===token\)\{clear\(\);setError\(t\.expired\);\}/);
 assert.doesNotMatch(ui,/localStorage|sessionStorage|indexedDB/);
});
test('C2R05: historial propio separado y misma ventana accesible con confirmación explícita; saludo sin envío',()=>{
 assert.match(ui,/history&&<section[^>]*assistant-history/);
 assert.equal((ui.match(/<dialog\s/g)||[]).length,1);
 assert.match(ui,/d\.showModal\(\);title\.current\?\.focus\(\)/);
 assert.match(ui,/onClick=\{\(\)=>void open\(c\.id,chat\?\.id===c\.id\)\}/);
 assert.match(ui,/async function create\(\).*onShow\(\);await run/);
 assert.match(ui,/if\(!chat\|\|!valid\|\|busy\)return/);
 assert.match(ui,/modo:mode,texto:question,idioma,version:selected\.version,confirmar:true/);
 assert.doesNotMatch(ui,/fetch\([^\n]*(?:groq|openai|ollama)/i);
 assert.match(ui,/Este saludo es de la interfaz, no una respuesta de IA/);
});
test('C2R05: minimizar cancela voz, limpia mensajes y adjuntos; reabre con autorización, no reenvía ni revela turnos ocultos',()=>{
 assert.match(ui,/function minimize\(\).*pararVoz\(\).*setMessages\(\[\]\).*setSource\(null\).*resetDoc\(\).*needsRevalidation\.current=!!chat;onMinimize\(\)/);
 assert.match(ui,/if\(chat&&accepted&&!showPolicy\)void open\(chat\.id,true\)/);
 assert.match(ui,/active\.current\?\.abort\(\);active\.current=null;pararVoz\(\)/);
 assert.match(ui,/visible&&\(!catalog\?\.vozGroq\|\|!audioAllowed\)&&<LocalVoiceControls/);
 assert.match(ui,/<label htmlFor="assistant-message-input">\{tr\('Mensaje','Message'\)\}<\/label><textarea id="assistant-message-input"[^>]*value=\{question\}/);
 const e2e=read('tests/e2e/asistente-c2r05.spec.ts');
 assert.match(e2e,/getByRole\('textbox',\{name:'Mensaje',exact:true\}\)\)\.toHaveValue\('Borrador ficticio'\)/);
 assert.match(e2e,/if\(revoked\.has\(auth\)\)return r\.fulfill\(\{status:401,json:\{\}\}\);expect\(sessions\.has\(auth\)\)\.toBeTruthy\(\)/);
 assert.match(ui,/!m\.oculto&&m\.fuentes\.map/);
 const showTurn=ui.slice(ui.indexOf('async function showTurn'),ui.indexOf('async function submit'));
 assert.match(showTurn,/req<Detail>\('asistente\/conversaciones\/'\+encodeURIComponent\(selected\.id\),signal\)/);
 assert.doesNotMatch(showTurn,/\/mensajes|confirmar:true/);
 assert.match(showTurn,/Turno guardado\. No se pudo revalidar el historial completo/);
});
test('C2R05: ventana acotada y adaptación móvil, registro universitario conserva tipo y prueba específica',()=>{
 assert.match(css,/\.assistant-dialog\[open\]\{display:flex/);
 assert.match(css,/\.assistant-dialog\{inset:0;margin:0;width:100%;max-width:100%;height:100dvh/);
 const grad=read('frontend/src/packages/pk04-actividades-antecedentes/AcademicRecords.tsx');
 const docente=read('frontend/src/packages/pk03-administrativa-docente/FacultyRequests.tsx');
 const e2e=read('tests/e2e/antecedentes-c2r03.spec.ts');
 assert.match(grad,/tr\('Registro universitario','University registration'\),graduation\.registro,v=>changeGrad\(\{registro:v\}\),50/);
 assert.doesNotMatch(grad,/Registro universitario \(texto\)/);
 assert.match(docente,/Nombre documentado/);
 assert.match(e2e,/getByLabel\('Registro universitario',\{exact:true\}\)\.fill\(grad\.registro\)/);
});
