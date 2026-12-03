import test from 'node:test';
import assert from 'node:assert/strict';
import { idValido, categoriaValida, paginaValida } from '../backend/src/packages/pk06-servicios-institucionales/business/publicaciones.model.ts';
import { idiomaValido, temaValido } from '../frontend/src/shared/preferences.ts';
import { texts } from '../frontend/src/shared/texts.ts';
test('identificador BIGINT se conserva y valida sin pérdida de precisión',()=>{for(const s of ['1','9007199254740993','9223372036854775807'])assert.equal(idValido(s),true);for(const s of ['0','-1','01','9223372036854775808','1 OR 1=1','1.1',''])assert.equal(idValido(s),false)});
test('filtros acotados',()=>{assert.equal(categoriaValida('COMUNICADO'),true);assert.equal(categoriaValida('LISTADO_RESULTADOS'),true);assert.equal(categoriaValida("' OR 1=1"),false);assert.equal(paginaValida('1000'),true);for(const s of ['0','1001','1.5','01','-1'])assert.equal(paginaValida(s),false)});
test('idioma y tema admitidos exclusivamente',()=>{for(const x of ['es','en'])assert.ok(idiomaValido(x));for(const x of ['auto','claro','oscuro','azul-marino'])assert.ok(temaValido(x));for(const x of [null,'fr','dark',{},'']){assert.equal(idiomaValido(x),false);assert.equal(temaValido(x),false)}});
test('paridad de textos públicos en ambos idiomas',()=>{assert.deepEqual(Object.keys(texts.es).sort(),Object.keys(texts.en).sort());for(const v of Object.values(texts.en))assert.ok(v.trim())});
