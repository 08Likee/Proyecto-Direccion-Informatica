import {openWorkspaceScreen} from './workspace-navigation';
import {test,expect} from './api-fixture';

const perfil={id:'1',nombreCompleto:'Persona Ficticia',nombreVisible:'Persona',correo:'ficticia@example.invalid',identificador:'C2A10-FICTICIO',idioma:'es',tema:'CLARO',roles:[],permisos:['CU31_USAR_ASISTENTE_BETA']};
const accessPath='**/src/packages/pk01-usuarios-seguridad/Access.tsx*';
const chatPath='**/src/packages/pk07-asistencia-inteligente/AssistantChat.tsx*';

test('C2A10: el portal no descarga Access antes de entrar y recupera el portal si falla el chunk',async({page})=>{
 let requests=0;await page.route(accessPath,async r=>{requests++;await r.abort('failed');});
 await page.goto('/');await expect(page.getByRole('heading',{name:'Conocimiento que transforma.'})).toBeVisible();expect(requests).toBe(0);
 await page.getByRole('button',{name:/Acceso institucional/}).click();await expect(page.getByRole('alert')).toContainText('No se pudo mostrar el módulo.');expect(requests).toBeGreaterThan(0);
 await page.getByRole('button',{name:'Volver',exact:true}).click();await expect(page.getByRole('heading',{name:'Conocimiento que transforma.'})).toBeVisible();
});

test('C2A10: fallo de carga de un panel no fuerza otro login ni envía operaciones',async({page})=>{
 let chunks=0,logins=0,chatCalls=0;
 await page.route(chatPath,async r=>{chunks++;await r.abort('failed');});
 await page.route('**/api/cuenta/sesion',r=>{logins++;return r.fulfill({json:{token:'x'.repeat(43),perfil}});});
 await page.route('**/api/cuenta/perfil',r=>r.fulfill({json:perfil}));
 await page.route('**/api/cuenta/transferencias',r=>r.fulfill({json:{director:false,candidatos:[],registros:[]}}));
 await page.route('**/api/asistente/**',r=>{chatCalls++;return r.fulfill({status:503,json:{message:'No debe consultarse'}});});
 await page.goto('/');await page.getByRole('button',{name:/Acceso institucional/}).click();await page.getByLabel('Correo institucional').fill(perfil.correo);await page.getByLabel('Contraseña',{exact:true}).fill('ficticia');await page.getByRole('button',{name:'Iniciar sesión'}).click();
 await expect(page.getByRole('heading',{name:'Bienvenido/a, Persona.'})).toBeVisible();expect(chunks).toBe(0);
 await openWorkspaceScreen(page,'Asistente inteligente');
 await expect(page.getByRole('alert').filter({hasText:'No se pudo mostrar el módulo.'})).toBeVisible();expect(chunks).toBeGreaterThan(0);expect(chatCalls).toBe(0);
 await page.getByRole('button',{name:'Volver',exact:true}).click();await expect(page.getByRole('heading',{name:'Bienvenido/a, Persona.'})).toBeVisible();expect(logins).toBe(1);
});
