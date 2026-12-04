import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {blocks,inline,relation} from '../frontend/src/packages/pk07-asistencia-inteligente/assistant-format.ts';
const read=p=>readFileSync(new URL('../'+p,import.meta.url),'utf8');
test('C2R061a: Markdown acotado preserva texto, títulos, énfasis, listas, tablas y código',()=>{
 const data=blocks('### UML\n\n- **Rol**\n- *Clase*\n\n| A | B |\n| --- | --- |\n| 1 | 2 |\n\n```text\nPersona --- Empresa\n```');
 assert.deepEqual(data.map(b=>b.kind),['heading','list','table','code']);assert.deepEqual(data[2].rows,[['A','B'],['1','2']]);assert.equal(data[3].lines[0],'Persona --- Empresa');assert.deepEqual(inline('**Rol** y `x`'),[{kind:'strong',text:'Rol'},{kind:'text',text:' y '},{kind:'code',text:'x'}]);
});
test('C2R061a: contenido no confiable se queda como texto; no HTML, JS ni imágenes remotas',()=>{
 const input='<img src=x onerror=alert(1)> [abrir](javascript:alert(1)) ![x](https://example.invalid/x)';assert.equal(blocks(input)[0].lines[0],input);assert.deepEqual(inline(input),[{kind:'text',text:input}]);const renderer=read('frontend/src/packages/pk07-asistencia-inteligente/AssistantFormatted.tsx');assert.doesNotMatch(renderer,/dangerouslySetInnerHTML|\beval\(|<img|<iframe|<a\s|\bfetch\(/);assert.match(renderer,/<code>\{lines\.join/);
});
test('C2R061a: arranque persistente DPAPI, fuera del repositorio, solo start y limpieza de entorno',()=>{
 const cfg=read('scripts/configuracion-groq-beta.ps1'),launcher=read('scripts/entorno-aceptacion-beta.ps1');assert.match(cfg,/Join-Path \$env:LOCALAPPDATA 'DI_Beta_Groq_Free'/);assert.match(cfg,/Read-Host .* -AsSecureString/);assert.match(cfg,/Export-Clixml -InputObject \$secret/);assert.match(cfg,/\$secret -isnot \[Security\.SecureString\]/);assert.doesNotMatch(cfg,/Set-Content|WriteAllText|Write-Host \$plain/);assert.match(launcher,/\$Mode -eq 'start' -and \$env:DI_BETA_GROQ_OFF -ne '1'/);assert.match(launcher,/finally \{\s*Remove-Item Env:DI_BETA_GROQ_KEY/);
});
test('C2R061a: enviar confirma explícitamente, requiere condiciones persistentes y revisión documental',()=>{
 const ui=read('frontend/src/packages/pk07-asistencia-inteligente/AssistantChat.tsx');assert.doesNotMatch(ui,/Revisé el mensaje, el ámbito y los criterios\. Confirmo el envío/);assert.match(ui,/onSubmit=\{submit\}/);assert.match(ui,/confirmar:true/);assert.match(ui,/He leído y acepto las condiciones de uso/);assert.doesNotMatch(ui,/Confirmo que el mensaje es ficticio/);assert.match(ui,/docConfirmed/);assert.match(ui,/setFloatingHistory\(true\);void refresh\(\)/);assert.match(ui,/!m\.oculto&&m\.emisor==='ASISTENTE'&&m\.modo==='GENERAL'/);
});

test('C2R061a: relación gráfica mínima, contenido complejo o no seguro conserva código literal',()=>{assert.deepEqual(relation('diagram',['Persona | trabaja en | Empresa']),['Persona','trabaja en','Empresa']);for(const r of [relation('mermaid',['Persona | trabaja en | Empresa']),relation('diagram',['<script> | x | B']),relation('diagram',['A | javascript:alert(1) | B']),relation('diagram',['A | x | B','C | y | D'])])assert.equal(r,null);});
