import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {unreadState,preferenceChangeAllowed} from '../frontend/src/app/workspace/toolbar-model.ts';
const read=p=>readFileSync(new URL('../'+p,import.meta.url),'utf8');
const access=read('frontend/src/packages/pk01-usuarios-seguridad/Access.tsx');
test('campana: distingue avisos reales, ausencia e incertidumbre, sin inventar totales',()=>{
 assert.equal(unreadState({registros:[{id:'9007199254740993',lectura:null}],haySiguiente:true}),'unread');
 assert.equal(unreadState({registros:[],haySiguiente:false}),'none');
 for(const malformed of [null,{}, {registros:[]},{registros:[],haySiguiente:true},{registros:[{id:'1',lectura:'2026-12-01'}]},{registros:[{id:1,lectura:null}]}])assert.equal(unreadState(malformed),'unknown');
});
test('preferencias rápidas: no reemplazan un formulario con modificaciones sin guardar',()=>{
 const saved={idioma:'es',tema:'claro'};
 assert.equal(preferenceChangeAllowed(saved,saved,'preferences'),true);
 assert.equal(preferenceChangeAllowed(saved,{...saved,tema:'oscuro'},'preferences'),false);
 assert.equal(preferenceChangeAllowed(saved,{...saved,idioma:'en'},'preferences'),false);
 assert.equal(preferenceChangeAllowed(saved,{...saved,idioma:'en'},'profile'),true);
});
test('preferencias rápidas: usan misma API y valores confirmados, evitan revalidación anterior a la escritura (estático)',()=>{
 assert.match(access,/request\('preferencias','PATCH',\{idioma:i,tema:fromTheme\(m\)\}\)/);
 assert.match(access,/liveToken.current===auth/);
 assert.match(access,/started===epoch.current&&!running.current/);
 assert.match(access,/persistPreferences\(v,savedTheme\)/);
 assert.match(access,/persistPreferences\(perfil.idioma,v\)/);
 assert.match(access,/preferenceChangeAllowed\(/);
});
test('campana: permiso efectivo, filtro propio, cancelación y actualización después de leer (estático)',()=>{
 const bell=read('frontend/src/app/workspace/NotificationShortcut.tsx');
 const panels=read('frontend/src/packages/pk06-servicios-institucionales/InstitutionalPanels.tsx');
 assert.match(access,/canOpen\('notifications',perfil\)&&<NotificationShortcut/);
 assert.match(bell,/avisos\?pagina=1&filtro=nuevos/);
 assert.match(bell,/Authorization:`Bearer \$\{token\}`/);
 assert.match(bell,/lifetime.abort\(\);clearInterval\(interval\)/);
 assert.match(bell,/response.ok\?unreadState/);
 assert.match(panels,/await req\('avisos\/'\+r.id,'PATCH',\{leido:!r.lectura\}\);props.onReadChanged\?\.\(\)/);
});
test('detalle: foco tras renderizado, desplazamiento con movimiento reducido y limpieza (estático)',()=>{
 const hook=read('frontend/src/shared/reveal-target.ts');
 assert.match(hook,/node.focus\(\{preventScroll:true\}\)/);
 assert.match(hook,/prefers-reduced-motion: reduce/);
 assert.match(hook,/cancelAnimationFrame\(frame\)/);
 for(const name of ['pk01-usuarios-seguridad/AuditPanel','pk01-usuarios-seguridad/AccountAdministration','pk01-usuarios-seguridad/RolesPanel','pk02-documental-solicitudes/Correspondence','pk02-documental-solicitudes/StudentRequests']){
   const src=read('frontend/src/packages/'+name+'.tsx');assert.match(src,/ref=\{detailTarget\} tabIndex=\{-1\}/);
 }
});
test('formularios: ayuda física y académica bilingüe enlazada; marca institucional en el menú (estático)',()=>{
 const req=read('frontend/src/packages/pk02-documental-solicitudes/StudentRequests.tsx');
 for(const id of ['physical-record-help','academic-period-help']){assert.ok(req.includes(`aria-describedby="${id}"`));assert.ok(req.includes(`id="${id}"`));}
 const workspace=read('frontend/src/app/workspace/Workspace.tsx');
 assert.ok(workspace.indexOf('className="workspace-brand"')<workspace.indexOf('className="workspace-user"'));
 assert.match(workspace,/className="workspace-toolbar"/);
 assert.match(read('frontend/src/design-system.css'),/\.workspace-toolbar[^}]*flex-wrap:wrap/);
});
