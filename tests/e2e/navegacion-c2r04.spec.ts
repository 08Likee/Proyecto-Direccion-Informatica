import {test,expect} from './api-fixture';
import {openWorkspaceScreen} from './workspace-navigation';
import type {Page} from '@playwright/test';

const director={id:'9007199254740993',nombreCompleto:'Director Ficticio',nombreVisible:'Director',correo:'r04@example.invalid',identificador:'R04-FICTICIO',idioma:'es',tema:'CLARO',roles:['DIRECTOR'],permisos:['CU01_CONSULTAR_CUENTAS_BETA','CU04_CONSULTAR_AUDITORIA_M01_BETA']};
const support={...director,id:'9007199254740994',nombreVisible:'Apoyo',correo:'r04-apoyo@example.invalid',roles:['PERSONAL_APOYO','CFG_PRUEBA'],nombresRoles:{CFG_PRUEBA:'Consulta documental'},permisos:['CU04_CONSULTAR_AUDITORIA_M01_BETA']};
async function login(page:Page,profile:typeof director=director){
 await page.getByRole('button',{name:/Acceso institucional/}).click();
 await page.getByLabel('Correo institucional').fill(profile.correo);
 await page.getByLabel('Contraseña',{exact:true}).fill('ficticia');
 await page.getByRole('button',{name:'Iniciar sesión'}).click();
 await expect(page.locator('.workspace-toolbar')).toBeVisible();
}
async function mocks(page:Page){
 const counts={accounts:0,audit:0,logout:0};
 const sessions=new Map<string,typeof director>();
 const auth=(r:{request:()=>{headers:()=>Record<string,string>}})=>r.request().headers().authorization;
 await page.route('**/api/cuenta/sesion',r=>{const perfil=r.request().postDataJSON().correo===support.correo?support:director;const token=(perfil.id===support.id?'y':'x').repeat(43);sessions.set('Bearer '+token,perfil);return r.fulfill({json:{token,perfil}});});
 // Revalidación periódica: responde únicamente para la sesión simulada activa.
 await page.route('**/api/cuenta/perfil',r=>{expect(r.request().method()).toBe('GET');const perfil=sessions.get(auth(r));return perfil?r.fulfill({json:perfil}):r.fulfill({status:401,json:{message:'Sesión no válida'}});});
 await page.route('**/api/cuenta/transferencias',r=>{expect(r.request().method()).toBe('GET');expect(sessions.has(auth(r))).toBeTruthy();return r.fulfill({json:{director:false,candidatos:[],registros:[]}});});
 await page.route('**/api/cuenta/administracion?*',r=>{expect(sessions.get(auth(r))?.id).toBe(director.id);counts.accounts++;return r.fulfill({json:{cuentas:[],pagina:1,haySiguiente:false,roles:[]}});});
 await page.route('**/api/cuenta/auditoria?*',r=>{expect(sessions.has(auth(r))).toBeTruthy();counts.audit++;return r.fulfill({json:{eventos:[],pagina:1,haySiguiente:false,actores:[],modulos:['M01']}});});
 await page.route('**/api/cuenta/salir',r=>{expect(sessions.delete(auth(r))).toBeTruthy();counts.logout++;return r.fulfill({json:{cerrada:true}});});
 return {counts,sessions};
}
async function showMenu(page:Page){const menu=page.getByRole('button',{name:'Menú',exact:true});if(await menu.isVisible()&&await menu.getAttribute('aria-expanded')==='false')await menu.click();}
const search=(page:Page)=>page.getByRole('combobox',{name:'Buscar funcionalidades'});
const suggestions=(page:Page,name='Funciones disponibles')=>page.getByRole('listbox',{name,exact:true});
const noMatches=(page:Page)=>page.locator('.function-search').getByRole('status').filter({hasText:'No hay funciones disponibles que coincidan.'});
const recent=(page:Page)=>page.getByRole('group',{name:'Usadas recientemente',exact:true});

test('C2R04: búsqueda por prefijo y teclado, sin consultas anticipadas ni funciones ajenas',async({page})=>{
 const {counts}=await mocks(page);await page.goto('/');await expect(search(page)).toHaveCount(0);await login(page);
 await search(page).fill('cuen');await expect(suggestions(page).getByRole('option',{name:/Cuentas del personal/})).toBeVisible();expect(counts.accounts).toBe(0);
 await search(page).press('Escape');await expect(suggestions(page)).toHaveCount(0);
 await search(page).fill('bitacora');await expect(suggestions(page).getByRole('option',{name:/Bitácora de actividades/})).toBeVisible();expect(counts.audit).toBe(0);
 await search(page).press('ArrowDown');await expect(search(page)).toHaveAttribute('aria-activedescendant',/audit$/);await search(page).press('Enter');await expect(page.getByRole('heading',{name:'Bitácora de actividades'})).toBeVisible();await expect.poll(()=>counts.audit).toBe(1);
 await search(page).fill('roles');await expect(noMatches(page)).toBeVisible();await expect(suggestions(page).getByRole('option')).toHaveCount(0);await expect(search(page)).toHaveAttribute('aria-expanded','false');
 await search(page).press('Escape');expect(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth)).toBeTruthy();
});
test('C2R04: paquete expandible conserva mapa funcional y no ejecuta consultas al expandir',async({page})=>{
 const {counts}=await mocks(page);await page.goto('/');await login(page);await showMenu(page);
 const nav=page.getByRole('navigation',{name:'Navegación privada'}), toggle=nav.getByRole('button',{name:'Gestión de Usuarios y Seguridad',exact:true});
 const group=nav.getByRole('group',{name:'Gestión de Usuarios y Seguridad',exact:true});
 await expect(toggle).toHaveAttribute('aria-expanded','false');await toggle.click();await expect(group.getByRole('button',{name:'Cuentas del personal',exact:true})).toBeVisible();await expect(group.getByRole('button',{name:'Roles y permisos',exact:true})).toHaveCount(0);await expect(group.getByRole('button',{name:'Roles y permisos Acceso restringido',exact:true})).toBeVisible();expect(counts.accounts).toBe(0);
 await toggle.click();await expect(group).toHaveCount(0);await toggle.click();await group.getByRole('button',{name:'Ver mapa funcional'}).click();await expect(page.getByRole('heading',{name:'Mapa funcional'})).toBeVisible();expect(counts.accounts).toBe(0);
 await openWorkspaceScreen(page,'Cuentas del personal');await expect(page.getByRole('heading',{name:'Cuentas del personal'})).toBeVisible();await expect.poll(()=>counts.accounts).toBe(1);
});
test('C2R04: recientes por cuenta y orden, persistencia y cierre superior',async({page})=>{
 const {counts}=await mocks(page);await page.goto('/');await login(page);
 await openWorkspaceScreen(page,'Cuentas del personal');await expect(page.getByRole('heading',{name:'Cuentas del personal'})).toBeVisible();await openWorkspaceScreen(page,'Bitácora de actividades');await expect(page.getByRole('heading',{name:'Bitácora de actividades'})).toBeVisible();await showMenu(page);
 await expect(recent(page).getByRole('button')).toHaveText(['Bitácora de actividades','Cuentas del personal']);
 await recent(page).getByRole('button',{name:'Cuentas del personal'}).click();await expect(page.getByRole('heading',{name:'Cuentas del personal'})).toBeVisible();await showMenu(page);await expect(recent(page).getByRole('button')).toHaveText(['Cuentas del personal','Bitácora de actividades']);
 await page.locator('.workspace-toolbar').getByRole('button',{name:'Cerrar sesión',exact:true}).click();await expect(page.getByRole('heading',{name:'Conocimiento que transforma.'})).toBeVisible();expect(counts.logout).toBe(1);
 await login(page,support);await showMenu(page);await expect(recent(page).getByRole('button')).toHaveCount(0);await search(page).fill('cuentas del personal');await expect(noMatches(page)).toBeVisible();await expect(suggestions(page).getByRole('option')).toHaveCount(0);await expect(search(page)).toHaveAttribute('aria-expanded','false');await search(page).press('Escape');
 await page.locator('.workspace-toolbar').getByRole('button',{name:'Cerrar sesión',exact:true}).click();await expect(page.getByRole('heading',{name:'Conocimiento que transforma.'})).toBeVisible();await login(page);await showMenu(page);await expect(recent(page).getByRole('button')).toHaveText(['Cuentas del personal','Bitácora de actividades']);expect(counts.logout).toBe(2);
});
test('C2R04: idioma interno, protección declarativa de traducción y barra en los cuatro temas',async({page})=>{
 const {sessions}=await mocks(page);let saved={...director};await page.route('**/api/cuenta/preferencias',r=>{expect(r.request().method()).toBe('PATCH');expect(sessions.has(r.request().headers().authorization)).toBeTruthy();saved={...saved,...r.request().postDataJSON()};sessions.set(r.request().headers().authorization,saved);return r.fulfill({json:saved});});await page.goto('/');await expect(page.locator('html')).toHaveAttribute('translate','no');await expect(page.locator('meta[name=google]')).toHaveAttribute('content','notranslate');await login(page);
 for(const theme of ['claro','oscuro','azul-marino','auto']){await page.getByLabel('Cambiar apariencia',{exact:true}).selectOption(theme);await expect(page.locator('html')).toHaveAttribute('data-theme',theme);expect(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth)).toBeTruthy();}
 await page.getByLabel('Cambiar idioma',{exact:true}).selectOption('en');await expect(page.locator('html')).toHaveAttribute('lang','en');await expect(page.locator('html')).toHaveAttribute('translate','no');const input=page.getByRole('combobox',{name:'Find functions'});await input.fill('staff');await expect(suggestions(page,'Available functions').getByRole('option',{name:/Staff accounts/})).toBeVisible();await expect(page.getByRole('button',{name:'Sign out',exact:true})).toBeVisible();
});

test('C2R062: los siete mapas son visibles, restricción y futuro distintos; sin llamadas de negocio',async({page})=>{
 const {counts}=await mocks(page);await page.goto('/');await login(page,support);await showMenu(page);
 const nav=page.getByRole('navigation',{name:'Navegación privada'});
 await expect(nav.locator('.workspace-package-toggle')).toHaveCount(7);
 await expect(page.locator('.workspace-user')).toContainText('Consulta documental');await expect(page.locator('.workspace-user')).not.toContainText('CFG_PRUEBA');
 const pk01=nav.getByRole('button',{name:'Gestión de Usuarios y Seguridad',exact:true});await pk01.click();
 const group=nav.getByRole('group',{name:'Gestión de Usuarios y Seguridad',exact:true});await group.getByRole('button',{name:'Cuentas del personal Acceso restringido',exact:true}).click();
 await expect(group.getByRole('status')).toContainText('Contactá al Director de Carrera');expect(counts.accounts).toBe(0);
 await group.getByRole('button',{name:'Ver mapa funcional',exact:true}).click();await expect(page.getByRole('heading',{name:'Mapa funcional'})).toBeVisible();
 await expect(page.locator('.workspace-case').filter({has:page.getByRole('heading',{name:'Administrar cuentas del personal',exact:true})})).toContainText('Acceso restringido');
 await showMenu(page);const future=nav.getByRole('button',{name:'Gestión y Planificación Académica',exact:true});await future.click();const futureGroup=nav.getByRole('group',{name:'Gestión y Planificación Académica',exact:true});await expect(futureGroup.getByText('Planificado · sin acceso operativo',{exact:true})).toHaveCount(6);
 await futureGroup.getByRole('button',{name:'Ver mapa funcional',exact:true}).click();await expect(page.getByRole('heading',{name:'Mapa funcional'})).toBeVisible();await expect(page.locator('.workspace-case')).toHaveCount(6);
 expect(counts.accounts).toBe(0);expect(counts.audit).toBe(0);expect(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth)).toBeTruthy();
});
