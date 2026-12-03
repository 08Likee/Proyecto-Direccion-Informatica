import {test,expect} from '@playwright/test';
import type {Page} from '@playwright/test';
const base={id:'1',nombreCompleto:'Persona Ficticia',nombreVisible:'Persona',correo:'ux@example.invalid',identificador:'TEST-UX',idioma:'es',tema:'CLARO',roles:['PERSONAL_APOYO'],permisos:[] as string[]};
async function login(page:Page,profile=base){
 await page.route('**/api/cuenta/sesion',r=>r.fulfill({json:{token:'x'.repeat(43),perfil:profile}}));
 await page.route('**/api/cuenta/transferencias',r=>r.fulfill({json:{director:false,candidatos:[],registros:[]}}));
 await page.goto('/');await page.getByRole('button',{name:/Acceso institucional/}).click();
 await page.getByLabel('Correo institucional').fill(profile.correo);await page.getByLabel('Contraseña',{exact:true}).fill('credencial ficticia');
 await page.getByRole('button',{name:'Iniciar sesión'}).click();
 await expect(page.locator('.workspace-toolbar')).toBeVisible();
}
async function navigate(page:Page,name:string){const menu=page.getByRole('button',{name:'Menú',exact:true});if(await menu.isVisible()&&await menu.getAttribute('aria-expanded')==='false')await menu.click();await page.getByRole('navigation',{name:'Navegación privada'}).getByRole('button',{name,exact:true}).click();}
test('accesos rápidos persisten preferencias y mantienen la barra sin desbordamiento',async({page})=>{
 let saved={...base};let calls=0;
 await page.route('**/api/cuenta/preferencias',r=>{const body=r.request().postDataJSON();calls++;saved={...saved,...body};return r.fulfill({json:saved});});
 await login(page);
 await expect(page.locator('.workspace-brand')).toContainText('Ingeniería Informática');
 await expect(page.locator('.toolbar-bell')).toHaveCount(0);
 await page.getByLabel('Cambiar apariencia',{exact:true}).selectOption('oscuro');await expect(page.locator('html')).toHaveAttribute('data-theme','oscuro');
 await page.getByLabel('Cambiar idioma',{exact:true}).selectOption('en');await expect(page.locator('html')).toHaveAttribute('lang','en');
 expect(saved.tema).toBe('OSCURO');expect(saved.idioma).toBe('en');expect(calls).toBe(2);
 expect(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth)).toBeTruthy();
});
test('la campana refleja avisos no leídos y abre el centro sin alterar su lectura',async({page})=>{
 const profile={...base,permisos:['AVISOS_PROPIOS_BETA']};
 const row={id:'1',tipo:'REGISTRAR_SOLICITUD',fecha:'2026-12-01T12:00:00Z',lectura:null,categoria:'especial',recurso:'1',correo:[],push:[]};
 let writes=0;
 await page.route('**/api/servicios/avisos?*',r=>r.fulfill({json:{registros:[row],pagina:1,haySiguiente:false}}));
 await page.route('**/api/servicios/avisos/1',r=>{writes++;return r.fulfill({json:{}});});
 await page.route('**/api/servicios/push',r=>r.fulfill({json:{habilitado:false,clavePublica:null}}));
 await login(page,profile);const bell=page.getByRole('button',{name:'Notificaciones: Hay avisos sin leer'});await expect(bell).toBeVisible();await bell.click();
 await expect(page.getByRole('heading',{name:'Centro de notificaciones'})).toBeVisible();expect(writes).toBe(0);
});
test('la bitácora desplaza y enfoca el detalle realmente consultado',async({page})=>{
 const profile={...base,permisos:['CU04_CONSULTAR_AUDITORIA_M01_BETA']};
 const event={id:'1',fecha:'2026-12-01T12:00:00Z',idActor:'1',actor:'Persona Ficticia',modulo:'M01',accion:'INICIO_SESION',recurso:'CUENTA_PERSONAL',resultado:'EXITOSO',canal:'WEB'};
 await page.route('**/api/cuenta/auditoria?*',r=>r.fulfill({json:{eventos:Array.from({length:15},(_,i)=>({...event,id:String(i+1)})),pagina:1,haySiguiente:false,actores:[],modulos:['M01']}}));
 await page.route('**/api/cuenta/auditoria/1',r=>r.fulfill({json:event}));
 await page.emulateMedia({reducedMotion:'reduce'});await login(page,profile);await navigate(page,'Bitácora de actividades');
 await page.getByRole('button',{name:'Ver detalle',exact:true}).first().click();const target=page.locator('.audit-panel .reveal-target');await expect(target).toBeFocused();await expect(target).toBeInViewport();
});

test('publicar exige guardar primero la imagen seleccionada y muestra el original (API simulada)',async({page})=>{
 const png=Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAgAAAAMCAIAAADQ/GvKAAAAFElEQVR4nGPUjp3DgA0wYRUd0RIAYsIBPH3iNSQAAAAASUVORK5CYII=','base64');
 const attachment={id:'42',nombre:'11.PNG',tamano:String(png.length),mime:'image/png'};
 let row={id:'7',publicacion:'7',version:2,revision:1,estado:'BORRADOR',tipo:'COMUNICADO',titulo:'Comunicado de prueba',contenido:'Texto de prueba',soloTexto:true,textoGestionable:true,adjuntos:[] as typeof attachment[],fechaPublicacion:null as string|null};
 let uploads=0,publishes=0;
 await page.route('**/api/servicios/publicaciones?*',r=>r.fulfill({json:{registros:[row],pagina:1,haySiguiente:false}}));
 await page.route('**/api/servicios/publicaciones/7/adjuntos',async r=>{uploads++;expect(r.request().headers()['x-beta-revision']).toBe('1');expect(r.request().postDataBuffer()).toEqual(png);row={...row,revision:2,soloTexto:false,adjuntos:[attachment]};await r.fulfill({json:{id:'7',archivo:'42'}});});
 await page.route('**/api/servicios/publicaciones/7/adjuntos/42',r=>r.fulfill({contentType:'application/octet-stream',body:png}));
 await page.route('**/api/servicios/publicaciones/7/publicar',async r=>{publishes++;expect(r.request().postDataJSON().revision).toBe(2);row={...row,estado:'PUBLICADA',fechaPublicacion:'2026-12-03T12:00:00Z'};await r.fulfill({json:{id:'7'}});});
 await page.route('**/api/publicaciones?*',r=>r.fulfill({json:row.estado==='PUBLICADA'?[{...row,portada:attachment}]:[]}));
 await page.route('**/api/publicaciones/7',r=>r.fulfill({json:row}));
 await page.route('**/api/publicaciones/7/adjuntos/42',r=>r.fulfill({contentType:'application/octet-stream',body:png}));
 await login(page,{...base,roles:['DIRECTOR'],permisos:['PUBLICACIONES_CONSULTAR_BETA','PUBLICACIONES_PREPARAR_BETA','PUBLICACIONES_AUTORIZAR_BETA']});
 await navigate(page,'Publicaciones institucionales');
 const draft=page.locator('article.correspondence-card').filter({has:page.getByRole('heading',{name:row.titulo,exact:true})});
 await draft.locator('input[type=file]').setInputFiles({name:'11.PNG',mimeType:'image/png',buffer:png});
 const publish=draft.getByRole('button',{name:'Autorizar y publicar'});await expect(publish).toBeDisabled();expect(publishes).toBe(0);
 page.on('dialog',d=>d.accept());await draft.getByRole('button',{name:'Añadir al borrador'}).click();
 await expect(draft.getByText('Portada automática')).toBeVisible();
 const preview=draft.locator('.publication-private-preview img');await draft.locator('.publication-private-preview').scrollIntoViewIfNeeded();await expect.poll(()=>preview.evaluateAll(imgs=>imgs.some(i=>(i as HTMLImageElement).naturalWidth>0))).toBeTruthy();
 await expect(publish).toBeEnabled();await publish.click();await expect(draft.getByRole('button',{name:'Retirar del portal'})).toBeVisible();expect(uploads).toBe(1);expect(publishes).toBe(1);
 // Public view in a new tab: no authorization header on image request.
 const visitor=await page.context().newPage();await visitor.route('**/api/publicaciones?*',r=>r.fulfill({json:[{...row,portada:attachment}]}));await visitor.route('**/api/publicaciones/7',r=>r.fulfill({json:row}));await visitor.route('**/api/publicaciones/7/adjuntos/42',r=>{expect(r.request().headers().authorization).toBeUndefined();return r.fulfill({contentType:'application/octet-stream',body:png})});
 await visitor.goto('/#publicaciones/7');await visitor.locator('.publication-gallery').scrollIntoViewIfNeeded();await expect.poll(()=>visitor.locator('.publication-gallery img').evaluateAll(imgs=>imgs.some(i=>(i as HTMLImageElement).naturalWidth>0))).toBeTruthy();await visitor.close();
});
