import {test,expect} from '@playwright/test';

test('apariencias: colores efectivos, modo automático y preferencia pública conservada',async({page})=>{
 await page.addInitScript(()=>{if(!localStorage.getItem('di-public-theme-v2'))localStorage.setItem('di-public-theme','oscuro');});
 await page.goto('/');
 await expect(page.locator('html')).toHaveAttribute('data-theme','azul-marino');
 const color=()=>page.locator('html').evaluate(e=>getComputedStyle(e).getPropertyValue('--bg').trim().toUpperCase());
 expect(await color()).toBe('#0B192C');
 await page.getByLabel('Apariencia',{exact:true}).selectOption('oscuro');
 await expect(page.locator('html')).toHaveAttribute('data-theme','oscuro');
 expect(await color()).toBe('#101010');
 await page.reload();await expect(page.locator('html')).toHaveAttribute('data-theme','oscuro');
 await page.getByLabel('Apariencia',{exact:true}).selectOption('auto');
 await page.emulateMedia({colorScheme:'dark'});expect(await color()).toBe('#101010');
 await page.emulateMedia({colorScheme:'light'});expect(await color()).toBe('#F2F5F9');
 await page.getByLabel('Apariencia',{exact:true}).selectOption('claro');
 expect(await color()).toBe('#F2F5F9');
 expect(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth)).toBeTruthy();
});

test('apariencias: menú azul marino en claro y preferencia privada sincronizada con API simulada',async({page})=>{
 const profile={id:'1',nombreCompleto:'Persona Ficticia',nombreVisible:'Persona',correo:'tema@example.invalid',identificador:'TEST-TEMA',idioma:'es',tema:'CLARO',roles:['PERSONAL_APOYO'],permisos:[]};
 await page.route('**/api/cuenta/sesion',r=>r.fulfill({json:{token:'x'.repeat(43),perfil:profile}}));
 await page.route('**/api/cuenta/preferencias',r=>{expect(r.request().postDataJSON()).toEqual({idioma:'es',tema:'AZUL_MARINO'});return r.fulfill({json:{...profile,tema:'AZUL_MARINO'}});});
 await page.goto('/');await page.getByRole('button',{name:/Acceso institucional/}).click();
 await page.getByLabel('Correo institucional').fill(profile.correo);await page.getByLabel('Contraseña',{exact:true}).fill('credencial ficticia');await page.getByRole('button',{name:'Iniciar sesión'}).click();
 await expect(page.locator('.workspace-sidebar')).toHaveCSS('background-color','rgb(16, 38, 74)');
 const menu=page.getByRole('button',{name:'Menú',exact:true});if(await menu.isVisible()&&await menu.getAttribute('aria-expanded')==='false')await menu.click();
 await page.getByRole('navigation',{name:'Navegación privada'}).getByRole('button',{name:'Preferencias personales',exact:true}).click();
 await page.getByLabel('Apariencia',{exact:true}).selectOption('azul-marino');await page.getByRole('button',{name:'Guardar preferencias'}).click();
 await expect(page.locator('html')).toHaveAttribute('data-theme','azul-marino');
 await expect(page.locator('.workspace-sidebar')).toHaveCSS('background-color','rgb(13, 32, 56)');
 expect(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth)).toBeTruthy();
});
