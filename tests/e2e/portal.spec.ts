import { test, expect } from '@playwright/test';
import AxeBuilder from '@axe-core/playwright';
import { fixturePdf } from '../../scripts/datos-aceptacion-beta.mjs';
test.beforeEach(async({page})=>{await page.route('**/api/publicaciones?*',r=>r.fulfill({json:[{id:'9007199254740993',tipo:'COMUNICADO',titulo:'Comunicado de prueba',contenido:'Texto de prueba sin datos reales.',fechaPublicacion:'2026-12-02T12:00:00Z'}]}));});
test('portal, idioma, tema y ausencia de autorregistro (API simulada)',async({page})=>{await page.goto('/');await expect(page.getByRole('heading',{name:'Conocimiento que transforma.'})).toBeVisible();await expect(page.getByText('Comunicado de prueba')).toBeVisible();await page.getByLabel('Idioma').selectOption('en');await page.getByLabel('Appearance').selectOption('oscuro');await page.reload();await expect(page.getByRole('heading',{name:'Knowledge that transforms.'})).toBeVisible();await expect(page.locator('html')).toHaveAttribute('data-theme','oscuro');await expect(page.getByText(/registrar cuenta/i)).toHaveCount(0);expect(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth)).toBeTruthy();});
test('recurso retirado no se muestra (API simulada)',async({page})=>{await page.route('**/api/publicaciones/9007199254740993',r=>r.fulfill({status:404,json:{message:'No disponible'}}));await page.goto('/');await page.getByRole('button',{name:'Leer publicación'}).click();await expect(page.getByText('Publicación no disponible',{exact:true})).toBeVisible();await expect(page.getByText('Texto de prueba sin datos reales.')).toHaveCount(0);});
test('accesibilidad automatizada inicial (API simulada)',async({page})=>{await page.goto('/');await expect(page.getByText('Comunicado de prueba')).toBeVisible();const result=await new AxeBuilder({page}).withTags(['wcag2a','wcag2aa','wcag21a','wcag21aa']).analyze();expect(result.violations).toEqual([]);});
test('enlace directo, recarga, navegación y retiro (API simulada)',async({page})=>{
 const id='9007199254740993';let withdrawn=false;
 await page.route('**/api/publicaciones/'+id,r=>withdrawn?r.fulfill({status:404,json:{message:'No disponible'}}):r.fulfill({json:{id,tipo:'COMUNICADO',titulo:'Detalle directo de prueba',contenido:'Texto ficticio',fechaPublicacion:'2026-12-02T12:00:00Z',adjuntos:[]}}));
 await page.goto('/#publicaciones/'+id);await expect(page.getByRole('heading',{name:'Detalle directo de prueba'})).toBeVisible();await page.reload();await expect(page.getByRole('heading',{name:'Detalle directo de prueba'})).toBeVisible();await page.getByRole('button',{name:'Volver a publicaciones'}).click();await expect(page.getByText('Comunicado de prueba')).toBeVisible();await page.goBack();await expect(page.getByRole('heading',{name:'Detalle directo de prueba'})).toBeVisible();withdrawn=true;await page.reload();await expect(page.getByText('Publicación no disponible',{exact:true})).toBeVisible();await expect(page.getByText('Texto ficticio')).toHaveCount(0);
});

test('portada raster, detalle completo, descarga y contacto (API simulada)',async({page})=>{
 const id='9007199254740993';
 const png=Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAgAAAAMCAIAAADQ/GvKAAAAFElEQVR4nGPUjp3DgA0wYRUd0RIAYsIBPH3iNSQAAAAASUVORK5CYII=','base64');
 const image={id:'42',nombre:'afiche.png',tamano:String(png.length),mime:'image/png'};
 const row={id,tipo:'COMUNICADO',titulo:'Afiche de prueba',contenido:'Contenido de prueba',fechaPublicacion:'2026-12-02T12:00:00Z'};
 await page.route('**/api/publicaciones?*',r=>r.fulfill({json:[{...row,portada:image}]}));
 await page.route('**/api/publicaciones/'+id,r=>r.fulfill({json:{...row,adjuntos:[image]}}));
 await page.route('**/api/publicaciones/'+id+'/adjuntos/42',r=>r.fulfill({contentType:'application/octet-stream',body:png}));
 await page.goto('/');await page.getByRole('heading',{name:row.titulo}).scrollIntoViewIfNeeded();
 await expect.poll(()=>page.locator('.publication-cover img').evaluateAll(imgs=>imgs.some(i=>(i as HTMLImageElement).naturalWidth>0))).toBeTruthy();
 await page.getByRole('button',{name:'Leer publicación'}).click();
 await expect.poll(()=>page.locator('.publication-gallery img').evaluateAll(imgs=>imgs.some(i=>(i as HTMLImageElement).naturalWidth>0))).toBeTruthy();
 await expect(page.getByRole('link',{name:/afiche.png/})).toHaveAttribute('download','');
 await page.getByRole('link',{name:'Información y contacto'}).click();await expect(page).toHaveURL(/#contacto$/);
 await expect(page.getByRole('link',{name:'c_informatica@uagrm.edu.bo'})).toHaveAttribute('href','mailto:c_informatica@uagrm.edu.bo');
});

test('PDF público bajo demanda, cierre y descarga conservada (API simulada)',async({page})=>{
 const id='9007199254740993';
 const pdf=fixturePdf('Vista previa',['Documento ficticio de aceptación.']);
 const row={id,tipo:'COMUNICADO',titulo:'Documento de prueba',contenido:'Contenido ficticio',fechaPublicacion:'2026-12-02T12:00:00Z',adjuntos:[{id:'42',nombre:'comunicado.pdf',tamano:String(pdf.length),mime:'application/pdf'}]};
 let reads=0,withdrawn=false;
 await page.route('**/api/publicaciones/'+id,r=>withdrawn?r.fulfill({status:404,json:{message:'No disponible'}}):r.fulfill({json:row}));
 await page.route('**/api/publicaciones/'+id+'/adjuntos/42',r=>{reads++;return r.fulfill({contentType:'application/octet-stream',body:pdf});});
 await page.goto('/#publicaciones/'+id);await expect(page.getByRole('heading',{name:row.titulo})).toBeVisible();
 const open=page.getByRole('button',{name:'Ver PDF',exact:true});await expect(open).toBeVisible();expect(reads).toBe(0);
 await open.click();await expect(page.locator('iframe[title="Vista previa de comunicado.pdf"]')).toHaveAttribute('src',/^blob:/);expect(reads).toBe(1);
 await expect(page.getByRole('link',{name:/comunicado\.pdf/})).toHaveAttribute('download','');
 await page.getByRole('button',{name:'Cerrar vista previa'}).click();await expect(page.locator('.publication-pdf-frame')).toHaveCount(0);
 withdrawn=true;await page.reload();await expect(page.getByText('Publicación no disponible',{exact:true})).toBeVisible();await expect(page.locator('.publication-pdf-frame')).toHaveCount(0);expect(reads).toBe(1);
});
