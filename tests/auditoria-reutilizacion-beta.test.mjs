import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {auditScopes,AUDIT_SCOPES,auditFilters,canReadAudit} from '../backend/src/packages/pk01-usuarios-seguridad/business/audit.model.ts';
import {reuseRequest,REUSE_PERMISSION} from '../backend/src/packages/pk02-documental-solicitudes/business/reutilizacion.model.ts';
import {canOpen} from '../frontend/src/app/workspace/navigation.ts';
const src=p=>readFileSync(new URL('../'+p,import.meta.url),'utf8');
test('auditoría ampliada: ámbitos independientes, sin acceso implícito por rol',()=>{
 for(const [m,p] of Object.entries(AUDIT_SCOPES)){assert.deepEqual(auditScopes({permisos:[p]}),[m]);assert.ok(canReadAudit({permisos:[p]}));assert.ok(canOpen('audit',{roles:[],permisos:[p]}));}
 assert.deepEqual(auditScopes({permisos:[AUDIT_SCOPES.M04,AUDIT_SCOPES.M02]}),['M02','M04']);
 assert.deepEqual(auditScopes({permisos:['DIRECTOR','CU05_CONSULTAR_CORRESPONDENCIA_BETA']}),[]);
 assert.equal(canOpen('audit',{roles:['DIRECTOR'],permisos:[]}),false);
});
test('auditoría ampliada: filtros cerrados por módulo, acción y recurso',()=>{
 assert.ok(auditFilters({modulo:'M02',accion:'REUTILIZAR_ARCHIVO',recurso:'CORRESPONDENCIA'}));assert.ok(auditFilters({modulo:'M04',accion:'PUBLICAR_LISTADO_RESULTADOS',recurso:'VERSION_PUBLICACION'}));
 for(const q of [{modulo:'M03'},{modulo:'__proto__'},{modulo:'M01 OR 1=1'},{accion:'DROP'},{recurso:'hash_contrasena'},{canal:'OTRO'}])assert.equal(auditFilters(q),undefined);
});
test('auditoría ampliada: listado, actores y detalle filtran por ámbitos efectivos; proyección sin secretos',()=>{
 const repo=src('backend/src/packages/pk01-usuarios-seguridad/data/access.repository.ts');const svc=src('backend/src/packages/pk01-usuarios-seguridad/business/access.service.ts');
 assert.match(repo,/v_auditoria_beta WHERE codigo_modulo=ANY\(\$1::text\[\]\)/);assert.match(repo,/v_auditoria_beta WHERE codigo_modulo=ANY\(\$10::text\[\]\)/);assert.match(repo,/WHERE id_auditoria=\$1::bigint AND codigo_modulo=ANY\(\$2::text\[\]\)/);
 assert.match(svc,/this\.repo\.auditEvent\(c,id,auditScopes\(p\)\)/);assert.match(svc,/f\.modulo&&!scopes\.some/);
 const sql=src('database/migrations/017_auditoria_reutilizacion_beta.sql');const view=sql.slice(sql.indexOf('CREATE VIEW'));assert.match(view,/security_barrier=true/);assert.match(view,/REVOKE ALL ON seguridad\.v_auditoria_beta FROM PUBLIC/);assert.doesNotMatch(view,/datos_anteriores|datos_nuevos|hash_contrasena|referencia_almacenamiento|id_recurso|motivo|GRANT SELECT ON seguridad\.auditoria\b/);
});
test('reutilización: destino y origen distintos, motivo explícito, BIGINT exacto y sin campos adicionales',()=>{
 const v={origen:'9007199254740993',archivo:'9223372036854775807',motivo:' Respaldo autorizado ',confirmado:true};
 assert.deepEqual(reuseRequest(v,'5'),{origen:v.origen,archivo:v.archivo,motivo:'Respaldo autorizado'});
 for(const x of [{...v,origen:'5'},{...v,origen:9},{...v,archivo:'9223372036854775808'},{...v,motivo:' '},{...v,motivo:'a\n'},{...v,motivo:'a'.repeat(501)},{...v,confirmado:false},{...v,ubicacion:'privada'},{...v,ambito:'especial'}])assert.equal(reuseRequest(x,'5'),null);
 assert.equal(reuseRequest(v,'0'),null);assert.equal(REUSE_PERMISSION,'CU05_REUTILIZAR_ARCHIVO_BETA');
});
test('reutilización: sólo correspondencia privada, integridad previa, vínculo único y auditoría de procedencia (estático)',()=>{
 const svc=src('backend/src/packages/pk02-documental-solicitudes/business/archivos.service.ts');const repo=src('backend/src/packages/pk02-documental-solicitudes/data/archivos.repository.ts');
 const part=svc.slice(svc.indexOf(' reuse('),svc.indexOf(' download('));assert.match(part,/kind!=='correspondencia'/);assert.match(part,/this\.rights\('correspondencia',true\),REUSE_PERMISSION/);assert.match(part,/this\.record\(c,'correspondencia',v.origen\)/);assert.ok(part.indexOf('this.repo.read(')<part.indexOf('this.repo.reuse('));assert.match(part,/this\.repo\.auditReuse\(c,actor,v.origen,dest,v.archivo,v.motivo\)/);
 const link=repo.slice(repo.indexOf(' async reuse('),repo.indexOf(' async auditReuse('));assert.match(link,/x.id_correspondencia=\$1 AND x.id_archivo=\$3/);assert.match(link,/a.referencia_documento IS NULL/);assert.match(link,/NOT EXISTS\(SELECT 1 FROM administrativo.solicitud_estudiantil_archivo/);assert.match(link,/NOT EXISTS\(SELECT 1 FROM transversal.version_publicacion_archivo/);assert.match(link,/ON CONFLICT \(id_correspondencia,id_archivo\) DO NOTHING/);assert.doesNotMatch(link,/INSERT INTO administrativo.archivo_documental|storage.save|UPDATE |DELETE /);
});
