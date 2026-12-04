import type {Page} from '@playwright/test';
import {expect} from './api-fixture';
import {live,packages} from '../../frontend/src/app/workspace/navigation';

// Exercise the sidebar instead of replacing navigation assertions with direct URLs.
export async function openWorkspaceScreen(page:Page,name:string){
 await expect(page.locator('.workspace-toolbar')).toBeVisible();
 const menu=page.getByRole('button',{name:'Menú',exact:true});
 if(await menu.isVisible()&&await menu.getAttribute('aria-expanded')==='false')await menu.click();
 const nav=page.getByRole('navigation',{name:'Navegación privada'});
 const fn=live.find(x=>x.es===name),pkg=packages.find(p=>p.es===name||p.cases.some(c=>c[0]===fn?.cu));
 if(fn?.cu==='03'){await nav.getByRole('group',{name:'Mi cuenta',exact:true}).getByRole('button',{name,exact:true}).click();return;}
 if(!pkg){await nav.getByRole('button',{name,exact:true}).click();return;}
 const toggle=nav.getByRole('button',{name:pkg.es,exact:true});
 if(await toggle.getAttribute('aria-expanded')==='false')await toggle.click();
 await nav.getByRole('group',{name:pkg.es,exact:true}).getByRole('button',{name:fn?name:'Ver mapa funcional',exact:true}).click();
}
