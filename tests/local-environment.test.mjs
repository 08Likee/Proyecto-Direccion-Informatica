import test from 'node:test';
import assert from 'node:assert/strict';
import { mkdtempSync, mkdirSync, writeFileSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import {loadLocalEnvironment} from '../backend/src/infrastructure/database/local-environment.ts';
test('carga .env de la raíz del proyecto y conserva variables de proceso',()=>{
 const root=mkdtempSync(join(tmpdir(),'di-env-'));const entry=join(root,'backend','src');mkdirSync(entry,{recursive:true});
 try{delete process.env.DI_TEST_LOCAL;process.env.DI_TEST_OVERRIDE='proceso';writeFileSync(join(root,'.env'),'DI_TEST_LOCAL=archivo\nDI_TEST_OVERRIDE=archivo\n');loadLocalEnvironment(entry);assert.equal(process.env.DI_TEST_LOCAL,'archivo');assert.equal(process.env.DI_TEST_OVERRIDE,'proceso');}finally{delete process.env.DI_TEST_LOCAL;delete process.env.DI_TEST_OVERRIDE;rmSync(root,{recursive:true,force:true});}
});
