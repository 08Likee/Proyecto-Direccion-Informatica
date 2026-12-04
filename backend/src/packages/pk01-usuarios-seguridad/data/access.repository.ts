import { randomUUID } from 'node:crypto';
import { Injectable, OnModuleDestroy, ServiceUnavailableException } from '@nestjs/common';
import { Pool, PoolClient, QueryResultRow } from 'pg';
import { databaseDiagnostic } from '../../../infrastructure/database/database-diagnostic';
import type { AccountFilters } from '../business/access.model';
import type { InvitationType } from '../business/invitation.model';
import type { AuditFilters, AuditScope } from '../business/audit.model';

export interface Cuenta extends QueryResultRow { id: string; correo: string; hash: string | null; estado: string; verificado: boolean; }
export interface Perfil extends QueryResultRow { id: string; nombreCompleto: string; nombreVisible: string; correo: string; identificador: string; idioma: 'es'|'en'; tema: 'CLARO'|'OSCURO'|'AZUL_MARINO'|'AUTOMATICO'; roles: string[]; nombresRoles?:Record<string,string>; permisos: string[]; }
@Injectable()
export class AccessRepository implements OnModuleDestroy {
  private readonly pool?: Pool;
  constructor() {
    const url = process.env.SECURITY_DATABASE_URL;
    if (!url) return;
    const parsed = new URL(url);
    if (!['postgres:', 'postgresql:'].includes(parsed.protocol) || decodeURIComponent(parsed.pathname.slice(1)) !== 'direccion_informatica_pruebas' || decodeURIComponent(parsed.username) !== 'di_beta_seguridad') throw new Error('Conexión de seguridad limitada a la base aislada y di_beta_seguridad.');
    this.pool = new Pool({connectionString:url,max:4,connectionTimeoutMillis:3000,statement_timeout:5000,application_name:'di-beta-seguridad'});
    this.pool.on('error',e=>console.error(databaseDiagnostic('pool_seguridad',e)));
  }
  async checkConnection(strict=false): Promise<void> {
    if (!this.pool) { console.warn('[DB-BETA] etapa=inicio_seguridad codigo=URL_AUSENTE'); if(strict)throw new Error('Conexion de aceptacion ausente'); return; }
    try { await this.pool.query('SELECT 1'); console.info('[DB-BETA] etapa=inicio_seguridad codigo=OK'); }
    catch (error) { console.error(databaseDiagnostic('inicio_seguridad',error)); if(strict)throw error; }
  }
  private db() { if (!this.pool) { console.error('[DB-BETA] etapa=configuracion_seguridad codigo=URL_AUSENTE'); throw new ServiceUnavailableException('Acceso institucional no configurado'); } return this.pool; }
  async cuenta(correo: string): Promise<Cuenta|undefined> {
    try { return (await this.db().query<Cuenta>(`SELECT id_cuenta::text id,lower(btrim(correo_institucional)) correo,hash_contrasena hash,estado_cuenta estado,correo_verificado_en IS NOT NULL verificado FROM seguridad.cuenta_personal WHERE lower(btrim(correo_institucional))=$1`,[correo])).rows[0]; }
    catch (e) { console.error(databaseDiagnostic('buscar_cuenta',e)); throw new ServiceUnavailableException('Acceso institucional no disponible'); }
  }
  async tx<T>(fn: (c:PoolClient)=>Promise<T>):Promise<T> {
    const pool=this.db(); let client:PoolClient;
    try { client=await pool.connect(); } catch (e) { console.error(databaseDiagnostic('conectar_seguridad',e)); throw new ServiceUnavailableException('Acceso institucional no disponible'); }
    let discard=false; let stage='iniciar_transaccion';
    try { await client.query('BEGIN ISOLATION LEVEL READ COMMITTED'); stage='cerrojo_m01'; await client.query('SELECT pg_advisory_xact_lock(20261126,101)'); stage='operacion_transaccional'; const result=await fn(client); stage='confirmar_transaccion'; await client.query('COMMIT'); return result; }
    catch(e) { if(stage!=='operacion_transaccional') console.error(databaseDiagnostic(stage,e)); try { await client.query('ROLLBACK'); } catch (rollbackError) { console.error(databaseDiagnostic('rollback',rollbackError)); discard=true; throw new ServiceUnavailableException('Acceso institucional no disponible'); } throw e; }
    finally { client.release(discard); }
  }
  async onModuleDestroy(){await this.pool?.end();}
  async auditar(c:PoolClient, accion:string, resultado:string, id:string|null, funcionalidad = 'CU03_ACCESO_BETA') {
    const r=await c.query(`INSERT INTO seguridad.auditoria(accion,tipo_recurso,id_recurso,resultado,canal,fecha_hora,id_cuenta_actor,id_funcionalidad) SELECT $1,CASE WHEN $3::text IS NULL THEN NULL ELSE 'CUENTA_PERSONAL' END,$3,$2,'WEB',clock_timestamp(),$3::bigint,f.id_funcionalidad FROM seguridad.funcionalidad f JOIN seguridad.modulo m USING(id_modulo) WHERE f.codigo_funcionalidad=$4 AND m.codigo_modulo='M01'`,[accion,resultado,id,funcionalidad]);
    if(r.rowCount!==1) throw new Error('Catálogo de auditoría CU03 no configurado');
  }
  async abrir(c:PoolClient, cuenta:Cuenta, hash:string, seconds:number):Promise<boolean> {
    const r=await c.query(`INSERT INTO seguridad.sesion_usuario(hash_identificador_sesion,fecha_inicio,fecha_expiracion,id_cuenta) SELECT $2,clock_timestamp(),clock_timestamp()+($3::int * interval '1 second'),id_cuenta FROM seguridad.cuenta_personal WHERE id_cuenta=$1 AND estado_cuenta='ACTIVA' AND correo_verificado_en IS NOT NULL AND hash_contrasena=$4 AND lower(btrim(correo_institucional))=$5`,[cuenta.id,hash,seconds,cuenta.hash,cuenta.correo]);
    return r.rowCount===1;
  }
  async perfil(c:PoolClient, hash:string):Promise<Perfil|undefined> {
    return (await c.query<Perfil>(`SELECT c.id_cuenta::text id,c.nombre_completo "nombreCompleto",c.nombre_visible "nombreVisible",c.correo_institucional correo,c.identificador_personal identificador,c.idioma_preferido idioma,c.tema_preferido tema,
      ARRAY(SELECT DISTINCT r.codigo_rol FROM seguridad.asignacion_rol a JOIN seguridad.rol r USING(id_rol) WHERE a.id_cuenta=c.id_cuenta AND a.fecha_inicio<=clock_timestamp() AND (a.fecha_fin IS NULL OR a.fecha_fin>clock_timestamp()) AND r.estado_rol='ACTIVO' ORDER BY r.codigo_rol) roles,
      COALESCE((SELECT jsonb_object_agg(q.codigo_rol,q.nombre) FROM (SELECT DISTINCT r.codigo_rol,r.nombre FROM seguridad.asignacion_rol a JOIN seguridad.rol r USING(id_rol) WHERE a.id_cuenta=c.id_cuenta AND a.fecha_inicio<=clock_timestamp() AND (a.fecha_fin IS NULL OR a.fecha_fin>clock_timestamp()) AND r.estado_rol='ACTIVO') q),'{}'::jsonb) "nombresRoles",
      ARRAY(SELECT DISTINCT p.codigo_permiso FROM seguridad.asignacion_rol a JOIN seguridad.rol r USING(id_rol) JOIN seguridad.rol_permiso rp USING(id_rol) JOIN seguridad.permiso p USING(id_permiso) WHERE a.id_cuenta=c.id_cuenta AND a.fecha_inicio<=clock_timestamp() AND (a.fecha_fin IS NULL OR a.fecha_fin>clock_timestamp()) AND r.estado_rol='ACTIVO' AND p.disponible AND (NOT p.reservado_director OR r.codigo_rol='DIRECTOR') ORDER BY p.codigo_permiso) permisos
      FROM seguridad.sesion_usuario s JOIN seguridad.cuenta_personal c USING(id_cuenta) WHERE s.hash_identificador_sesion=$1 AND s.fecha_cierre IS NULL AND s.fecha_revocacion IS NULL AND s.fecha_expiracion>clock_timestamp() AND c.estado_cuenta='ACTIVA' AND c.correo_verificado_en IS NOT NULL`,[hash])).rows[0];
  }
  async cerrar(c:PoolClient, hash:string) { await c.query(`UPDATE seguridad.sesion_usuario SET fecha_cierre=clock_timestamp() WHERE hash_identificador_sesion=$1 AND fecha_cierre IS NULL AND fecha_revocacion IS NULL`,[hash]); }
  async preferencias(c:PoolClient,id:string,idioma:string,tema:string) { await c.query(`UPDATE seguridad.cuenta_personal SET idioma_preferido=$2,tema_preferido=$3 WHERE id_cuenta=$1 AND estado_cuenta='ACTIVA'`,[id,idioma,tema]); }
  async nombre(c:PoolClient,id:string,nombre:string) { await c.query(`UPDATE seguridad.cuenta_personal SET nombre_visible=$2 WHERE id_cuenta=$1 AND estado_cuenta='ACTIVA'`,[id,nombre]); }
  async hashActual(c:PoolClient,id:string):Promise<string|null> {
    return (await c.query<{hash:string|null}>(`SELECT hash_contrasena hash FROM seguridad.cuenta_personal WHERE id_cuenta=$1 AND estado_cuenta='ACTIVA'`,[id])).rows[0]?.hash??null;
  }
  async cambiarHash(c:PoolClient,id:string,anterior:string,nuevo:string) {
    const updated=await c.query(`UPDATE seguridad.cuenta_personal SET hash_contrasena=$3 WHERE id_cuenta=$1 AND hash_contrasena=$2 AND estado_cuenta='ACTIVA'`,[id,anterior,nuevo]);
    if(updated.rowCount!==1)throw new Error('Credencial cambió durante la operación');
    await c.query(`UPDATE seguridad.sesion_usuario SET fecha_revocacion=greatest(clock_timestamp(),fecha_inicio),motivo_revocacion='CAMBIO_CONTRASENA' WHERE id_cuenta=$1 AND fecha_revocacion IS NULL AND fecha_cierre IS NULL`,[id]);
    await c.query(`UPDATE seguridad.token_seguridad SET fecha_revocacion=greatest(clock_timestamp(),fecha_creacion) WHERE id_cuenta=$1 AND fecha_consumo IS NULL AND fecha_revocacion IS NULL`,[id]);
  }
  async rolesCatalogo(c:PoolClient) {
    return (await c.query<{codigo:string;nombre:string;estado:string;protegido:boolean}>(`SELECT codigo_rol codigo,nombre,estado_rol estado,es_protegido protegido FROM seguridad.rol ORDER BY nombre,codigo_rol`)).rows;
  }
  async cuentas(c:PoolClient,f:AccountFilters) {
    const result=await c.query(`SELECT cp.id_cuenta::text id,cp.nombre_completo "nombreCompleto",cp.correo_institucional correo,cp.identificador_personal identificador,cp.estado_cuenta estado,
      ARRAY(SELECT r.codigo_rol FROM seguridad.asignacion_rol a JOIN seguridad.rol r USING(id_rol) WHERE a.id_cuenta=cp.id_cuenta AND a.fecha_inicio<=clock_timestamp() AND (a.fecha_fin IS NULL OR a.fecha_fin>clock_timestamp()) AND r.estado_rol='ACTIVO' ORDER BY r.codigo_rol) roles
      FROM seguridad.cuenta_personal cp WHERE
      ($1::text IS NULL OR strpos(lower(cp.nombre_completo),lower($1))>0)
      AND ($2::text IS NULL OR lower(btrim(cp.correo_institucional))=$2)
      AND ($3::text IS NULL OR cp.identificador_personal=$3)
      AND ($4::text IS NULL OR EXISTS(SELECT 1 FROM seguridad.asignacion_rol a JOIN seguridad.rol r USING(id_rol) WHERE a.id_cuenta=cp.id_cuenta AND a.fecha_inicio<=clock_timestamp() AND (a.fecha_fin IS NULL OR a.fecha_fin>clock_timestamp()) AND r.estado_rol='ACTIVO' AND r.codigo_rol=$4))
      AND ($5::text IS NULL OR cp.estado_cuenta=$5) ORDER BY lower(cp.nombre_completo),cp.id_cuenta LIMIT 26 OFFSET $6`,[f.nombre,f.correo,f.identificador,f.rol,f.estado,(f.pagina-1)*25]);
    return {cuentas:result.rows.slice(0,25),pagina:f.pagina,haySiguiente:result.rows.length>25&&f.pagina<500};
  }
  async auditActors(c:PoolClient,scopes:readonly AuditScope[]) {
    return (await c.query<{id:string;nombre:string}>(`SELECT DISTINCT id_cuenta_actor::text id,actor nombre FROM seguridad.v_auditoria_beta WHERE codigo_modulo=ANY($1::text[]) AND id_cuenta_actor IS NOT NULL AND actor IS NOT NULL ORDER BY nombre,id LIMIT 500`,[scopes])).rows;
  }
  async auditEvents(c:PoolClient,f:AuditFilters,scopes:readonly AuditScope[]) {
    const result=await c.query(`SELECT id_auditoria::text id,fecha_hora fecha,id_cuenta_actor::text "idActor",actor,codigo_modulo modulo,accion,tipo_recurso recurso,resultado,canal FROM seguridad.v_auditoria_beta WHERE codigo_modulo=ANY($10::text[]) AND
      ($1::date IS NULL OR fecha_hora >= ($1::date::timestamp AT TIME ZONE 'America/La_Paz'))
      AND ($2::date IS NULL OR fecha_hora < (($2::date+1)::timestamp AT TIME ZONE 'America/La_Paz'))
      AND ($3::text IS NULL OR ($3='DESCONOCIDO' AND id_cuenta_actor IS NULL) OR id_cuenta_actor::text=$3)
      AND ($4::text IS NULL OR codigo_modulo=$4) AND ($5::text IS NULL OR accion=$5)
      AND ($6::text IS NULL OR ($6='SIN_RECURSO' AND tipo_recurso IS NULL) OR tipo_recurso=$6)
      AND ($7::text IS NULL OR resultado=$7) AND ($8::text IS NULL OR canal=$8)
      ORDER BY fecha_hora DESC,id_auditoria DESC LIMIT 26 OFFSET $9`,[f.desde,f.hasta,f.actor,f.modulo,f.accion,f.recurso,f.resultado,f.canal,(f.pagina-1)*25,scopes]);
    return {eventos:result.rows.slice(0,25),pagina:f.pagina,haySiguiente:result.rows.length>25&&f.pagina<500};
  }
  async auditEvent(c:PoolClient,id:string,scopes:readonly AuditScope[]) {
    return (await c.query(`SELECT id_auditoria::text id,fecha_hora fecha,id_cuenta_actor::text "idActor",actor,codigo_modulo modulo,accion,tipo_recurso recurso,resultado,canal FROM seguridad.v_auditoria_beta WHERE id_auditoria=$1::bigint AND codigo_modulo=ANY($2::text[])`,[id,scopes])).rows[0];
  }
  async auditDetailAccess(c:PoolClient,actor:string,event:string) {
    const r=await c.query(`INSERT INTO seguridad.auditoria(accion,tipo_recurso,id_recurso,resultado,canal,fecha_hora,id_cuenta_actor,id_funcionalidad) SELECT 'CONSULTAR_DETALLE_AUDITORIA','AUDITORIA',$2,'EXITOSO','WEB',clock_timestamp(),$1::bigint,id_funcionalidad FROM seguridad.funcionalidad WHERE codigo_funcionalidad='CU04_AUDITORIA_BETA'`,[actor,event]);
    if(r.rowCount!==1)throw new Error('Catalogo CU04 no configurado');
  }

  async rolePermissions(c:PoolClient) {
    return (await c.query<{id:string;nombre:string;descripcion:string|null;operacion:string;funcionalidad:string;reservado:boolean;disponible:boolean}>(`SELECT p.id_permiso::text id,p.nombre,p.descripcion,p.operacion,f.nombre funcionalidad,p.reservado_director reservado,p.disponible FROM seguridad.permiso p JOIN seguridad.funcionalidad f USING(id_funcionalidad) ORDER BY f.nombre,p.nombre,p.id_permiso`)).rows;
  }
  async managedRoles(c:PoolClient) {
    return (await c.query<{id:string;nombre:string;descripcion:string|null;tipo:string;protegido:boolean;estado:string;permisos:string[];usuarios:{id:string;nombre:string}[]}>(`SELECT r.id_rol::text id,r.nombre,r.descripcion,r.tipo_rol tipo,r.es_protegido protegido,r.estado_rol estado,
      ARRAY(SELECT rp.id_permiso::text FROM seguridad.rol_permiso rp WHERE rp.id_rol=r.id_rol ORDER BY rp.id_permiso) permisos,
      COALESCE((SELECT jsonb_agg(jsonb_build_object('id',q.id,'nombre',q.nombre) ORDER BY q.nombre,q.id) FROM (SELECT DISTINCT a.id_cuenta::text id,cp.nombre_completo nombre FROM seguridad.asignacion_rol a JOIN seguridad.cuenta_personal cp USING(id_cuenta) WHERE a.id_rol=r.id_rol AND a.fecha_inicio<=clock_timestamp() AND (a.fecha_fin IS NULL OR a.fecha_fin>clock_timestamp())) q),'[]'::jsonb) usuarios
      FROM seguridad.rol r ORDER BY r.es_protegido DESC,r.nombre,r.id_rol`)).rows;
  }
  async createManagedRole(c:PoolClient,nombre:string,descripcion:string) {
    return (await c.query<{id:string}>(`INSERT INTO seguridad.rol(codigo_rol,nombre,descripcion,tipo_rol,es_protegido,estado_rol) VALUES ($1,$2,NULLIF($3,''),'CONFIGURABLE',false,'ACTIVO') RETURNING id_rol::text id`,['CFG_'+randomUUID().replace(/-/g,'').toUpperCase(),nombre,descripcion])).rows[0].id;
  }
  async replaceManagedPermissions(c:PoolClient,id:string,ids:string[]) {
    await c.query(`DELETE FROM seguridad.rol_permiso WHERE id_rol=$1::bigint AND NOT(id_permiso=ANY($2::bigint[]))`,[id,ids]);
    await c.query(`INSERT INTO seguridad.rol_permiso(id_rol,id_permiso) SELECT $1::bigint,p.id_permiso FROM seguridad.permiso p WHERE p.id_permiso=ANY($2::bigint[]) ON CONFLICT DO NOTHING`,[id,ids]);
  }
  async auditRole(c:PoolClient,actor:string,action:string,id:string|null,before:unknown,after:unknown) {
    const r=await c.query(`INSERT INTO seguridad.auditoria(accion,tipo_recurso,id_recurso,resultado,canal,fecha_hora,id_cuenta_actor,id_funcionalidad,datos_anteriores,datos_nuevos) SELECT $1,CASE WHEN $3::text IS NULL THEN NULL ELSE 'ROL' END,$3,'EXITOSO','WEB',clock_timestamp(),$2::bigint,id_funcionalidad,$4::jsonb,$5::jsonb FROM seguridad.funcionalidad WHERE codigo_funcionalidad='CU02_ROLES_BETA'`,[action,actor,id,before===null?null:JSON.stringify(before),after===null?null:JSON.stringify(after)]);
    if(r.rowCount!==1)throw new Error('Catálogo de roles no configurado');
  }

  async staffSnapshot(c:PoolClient,id:string) {
    return (await c.query<{identificador:string;estado:string;roles:string[];protegido:boolean;correo:string;correoPendiente:string|null}>(`SELECT cp.identificador_personal identificador,cp.estado_cuenta estado,lower(btrim(cp.correo_institucional)) correo,cp.correo_pendiente_verificacion "correoPendiente",
      ARRAY(SELECT r.codigo_rol FROM seguridad.asignacion_rol a JOIN seguridad.rol r USING(id_rol) WHERE a.id_cuenta=cp.id_cuenta AND a.fecha_inicio<=clock_timestamp() AND (a.fecha_fin IS NULL OR a.fecha_fin>clock_timestamp()) ORDER BY r.codigo_rol) roles,
      EXISTS(SELECT 1 FROM seguridad.asignacion_rol a JOIN seguridad.rol r USING(id_rol) WHERE a.id_cuenta=cp.id_cuenta AND a.fecha_fin IS NULL AND r.es_protegido) protegido
      FROM seguridad.cuenta_personal cp WHERE cp.id_cuenta=$1::bigint`,[id])).rows[0];
  }
  async staffRoles(c:PoolClient) {
    return (await c.query<{codigo:string;nombre:string;protegido:boolean;estado:string;asistente:boolean;soloAsistente:boolean}>(`SELECT r.codigo_rol codigo,r.nombre,r.es_protegido protegido,r.estado_rol estado, EXISTS(SELECT 1 FROM seguridad.rol_permiso rp JOIN seguridad.permiso p USING(id_permiso) WHERE rp.id_rol=r.id_rol AND p.codigo_permiso='CU31_USAR_ASISTENTE_BETA' AND p.disponible AND NOT p.reservado_director) asistente, (SELECT count(*)=1 AND bool_and(p.codigo_permiso='CU31_USAR_ASISTENTE_BETA' AND p.disponible AND NOT p.reservado_director) FROM seguridad.rol_permiso rp JOIN seguridad.permiso p USING(id_permiso) WHERE rp.id_rol=r.id_rol) "soloAsistente" FROM seguridad.rol r ORDER BY r.nombre,r.codigo_rol`)).rows;
  }
  async staffIdentifier(c:PoolClient,id:string,identificador:string){
    await c.query(`UPDATE seguridad.cuenta_personal SET identificador_personal=$2 WHERE id_cuenta=$1::bigint`,[id,identificador]);
  }
  async staffState(c:PoolClient,id:string,estado:string){
    await c.query(`UPDATE seguridad.cuenta_personal SET estado_cuenta=$2 WHERE id_cuenta=$1::bigint`,[id,estado]);
    if(estado==='INACTIVA')await c.query(`UPDATE seguridad.token_seguridad SET fecha_revocacion=greatest(clock_timestamp(),fecha_creacion) WHERE id_cuenta=$1::bigint AND fecha_consumo IS NULL AND fecha_revocacion IS NULL`,[id]);
  }
  async staffAssignments(c:PoolClient,id:string,roles:string[]){
    await c.query(`SELECT seguridad.beta_asignar_roles($1::bigint,$2::text[])`,[id,roles]);
  }
  async auditStaff(c:PoolClient,actor:string,id:string,action:string,before:unknown,after:unknown){
    const result=await c.query(`INSERT INTO seguridad.auditoria(accion,tipo_recurso,id_recurso,resultado,canal,fecha_hora,id_cuenta_actor,id_funcionalidad,datos_anteriores,datos_nuevos) SELECT $1,'CUENTA_PERSONAL',$2,'EXITOSO','WEB',clock_timestamp(),$3::bigint,id_funcionalidad,$4::jsonb,$5::jsonb FROM seguridad.funcionalidad WHERE codigo_funcionalidad=$6`,[action,id,actor,JSON.stringify(before),JSON.stringify(after),action==='MODIFICAR_ASIGNACIONES'?'CU02_ROLES_BETA':'CU01_ADMIN_CUENTAS_BETA']);
    if(result.rowCount!==1)throw new Error('Catálogo de administración no configurado');
  }

  async createStaff(c:PoolClient,data:{nombre:string;correo:string;identificador:string;rol:string},roles:string[]){
    const r=await c.query<{id:string}>(`INSERT INTO seguridad.cuenta_personal(nombre_completo,nombre_visible,correo_institucional,identificador_personal,estado_cuenta,idioma_preferido,tema_preferido,fecha_creacion) VALUES($1,$1,$2,$3,'PENDIENTE_ACTIVACION','es','AUTOMATICO',clock_timestamp()) RETURNING id_cuenta::text id`,[data.nombre,data.correo,data.identificador]);
    const id=r.rows[0].id;await this.staffAssignments(c,id,roles);return id;
  }
  async invitationAccount(c:PoolClient,where:'id'|'correo',value:string){
    return (await c.query<{id:string;correo:string;estado:string;verificado:boolean}>(`SELECT id_cuenta::text id,correo_institucional correo,estado_cuenta estado,correo_verificado_en IS NOT NULL verificado FROM seguridad.cuenta_personal WHERE ${where==='id'?'id_cuenta=$1::bigint':'lower(btrim(correo_institucional))=$1'}`,[value])).rows[0];
  }
  async issueInvitation(c:PoolClient,id:string,correo:string,tipo:InvitationType|'VERIFICACION_CORREO',hash:string,seconds:number){
    await c.query(`UPDATE seguridad.token_seguridad SET fecha_revocacion=greatest(clock_timestamp(),fecha_creacion) WHERE id_cuenta=$1::bigint AND tipo_token=$2 AND fecha_consumo IS NULL AND fecha_revocacion IS NULL`,[id,tipo]);
    await c.query(`INSERT INTO seguridad.token_seguridad(tipo_token,correo_destino,hash_token,fecha_creacion,fecha_expiracion,id_cuenta) VALUES($1,$2,$3,clock_timestamp(),clock_timestamp()+$4::int*interval '1 second',$5::bigint)`,[tipo,correo,hash,seconds,id]);
  }
  async redeemInvitation(c:PoolClient,tipo:InvitationType,token:string,correo:string,hash:string){
    const r=await c.query<{id:string;cuenta:string}>(`SELECT t.id_token::text id,t.id_cuenta::text cuenta FROM seguridad.token_seguridad t JOIN seguridad.cuenta_personal cp USING(id_cuenta) WHERE t.hash_token=$1 AND t.tipo_token=$2 AND lower(btrim(t.correo_destino))=$3 AND lower(btrim(cp.correo_institucional))=$3 AND t.fecha_consumo IS NULL AND t.fecha_revocacion IS NULL AND t.fecha_expiracion>clock_timestamp() AND (($2='ACTIVACION' AND cp.estado_cuenta='PENDIENTE_ACTIVACION') OR ($2='RECUPERACION' AND cp.estado_cuenta='ACTIVA' AND cp.correo_verificado_en IS NOT NULL)) AND ($2<>'ACTIVACION' OR EXISTS(SELECT 1 FROM seguridad.asignacion_rol a JOIN seguridad.rol r USING(id_rol) WHERE a.id_cuenta=cp.id_cuenta AND a.fecha_inicio<=clock_timestamp() AND (a.fecha_fin IS NULL OR a.fecha_fin>clock_timestamp()) AND r.estado_rol='ACTIVO'))`,[token,tipo,correo]);
    const match=r.rows[0];if(!match)return;
    const consumed=await c.query(`UPDATE seguridad.token_seguridad SET fecha_consumo=clock_timestamp() WHERE id_token=$1::bigint AND fecha_consumo IS NULL AND fecha_revocacion IS NULL AND fecha_expiracion>clock_timestamp()`,[match.id]);
    if(consumed.rowCount!==1)return;
    if(tipo==='ACTIVACION'){
      const a=await c.query(`UPDATE seguridad.cuenta_personal SET hash_contrasena=$2,estado_cuenta='ACTIVA',correo_verificado_en=greatest(clock_timestamp(),fecha_creacion) WHERE id_cuenta=$1::bigint AND estado_cuenta='PENDIENTE_ACTIVACION'`,[match.cuenta,hash]);if(a.rowCount!==1)throw Error('Cuenta cambio');
    }else{
      const a=await c.query(`UPDATE seguridad.cuenta_personal SET hash_contrasena=$2 WHERE id_cuenta=$1::bigint AND estado_cuenta='ACTIVA'`,[match.cuenta,hash]);if(a.rowCount!==1)throw Error('Cuenta cambio');
    }
    await c.query(`UPDATE seguridad.sesion_usuario SET fecha_revocacion=greatest(clock_timestamp(),fecha_inicio),motivo_revocacion='CAMBIO_CONTRASENA' WHERE id_cuenta=$1::bigint AND fecha_cierre IS NULL AND fecha_revocacion IS NULL`,[match.cuenta]);
    await c.query(`UPDATE seguridad.token_seguridad SET fecha_revocacion=greatest(clock_timestamp(),fecha_creacion) WHERE id_cuenta=$1::bigint AND fecha_consumo IS NULL AND fecha_revocacion IS NULL`,[match.cuenta]);
    return match.cuenta;
  }
  async revokeInvitation(c:PoolClient,hash:string){await c.query(`UPDATE seguridad.token_seguridad SET fecha_revocacion=greatest(clock_timestamp(),fecha_creacion) WHERE hash_token=$1 AND fecha_consumo IS NULL AND fecha_revocacion IS NULL`,[hash]);}

  async invitationDeliverable(c:PoolClient,id:string,correo:string,tipo:string,hash:string){
    return !!(await c.query(`SELECT 1 FROM seguridad.token_seguridad t JOIN seguridad.cuenta_personal cp USING(id_cuenta) WHERE t.id_cuenta=$1 AND t.correo_destino=$2 AND t.tipo_token=$3 AND t.hash_token=$4 AND t.fecha_consumo IS NULL AND t.fecha_revocacion IS NULL AND t.fecha_expiracion>clock_timestamp() AND (($3='ACTIVACION' AND cp.estado_cuenta='PENDIENTE_ACTIVACION' AND cp.correo_institucional=$2) OR ($3='RECUPERACION' AND cp.estado_cuenta='ACTIVA' AND cp.correo_verificado_en IS NOT NULL AND cp.correo_institucional=$2) OR ($3='VERIFICACION_CORREO' AND cp.estado_cuenta='ACTIVA' AND cp.correo_verificado_en IS NOT NULL AND cp.correo_pendiente_verificacion=$2))`,[id,correo,tipo,hash])).rowCount;
  }
  async auditInvitation(c:PoolClient,id:string,actor:string|null,tipo:InvitationType|'VERIFICACION_CORREO',delivery:'CAPTURADA_LOCAL'|'ACEPTADA_PROVEEDOR'|'FALLIDA'|'INCIERTA'){
    const accion=delivery==='CAPTURADA_LOCAL'?(tipo==='ACTIVACION'?'CAPTURA_INVITACION':tipo==='VERIFICACION_CORREO'?'CAPTURA_VERIFICACION_CORREO':'CAPTURA_RECUPERACION'):'ENTREGA_ENLACE_SEGURIDAD';
    const r=await c.query(`INSERT INTO seguridad.auditoria(accion,tipo_recurso,id_recurso,resultado,canal,fecha_hora,id_cuenta_actor,id_funcionalidad) SELECT $1,'CUENTA_PERSONAL',$2,$3,'WEB',clock_timestamp(),$4::bigint,id_funcionalidad FROM seguridad.funcionalidad WHERE codigo_funcionalidad='CU03_ACCESO_BETA'`,[accion,id,delivery==='CAPTURADA_LOCAL'||delivery==='ACEPTADA_PROVEEDOR'?'EXITOSO':'FALLIDO',actor]);
    if(r.rowCount!==1)throw Error('Catálogo de acceso no configurado');
  }

  async consultarTransferencias(c:PoolClient,hash:string){return (await c.query(`SELECT seguridad.beta_consultar_transferencias($1) resultado`,[hash])).rows[0].resultado;}
  async operarTransferencia(c:PoolClient,hash:string,operacion:string,id:string,correo:string|null,motivo:string|null){return (await c.query(`SELECT seguridad.beta_operar_transferencia($1,$2,$3::bigint,$4,$5) resultado`,[hash,operacion,id,correo,motivo])).rows[0].resultado;}

  async setPendingEmail(c:PoolClient,id:string,correo:string|null){
    const r=await c.query(`UPDATE seguridad.cuenta_personal SET correo_pendiente_verificacion=$2 WHERE id_cuenta=$1::bigint AND estado_cuenta='ACTIVA'`,[id,correo]);if(r.rowCount!==1)throw Error('Cuenta cambio');
    await c.query(`UPDATE seguridad.token_seguridad SET fecha_revocacion=greatest(clock_timestamp(),fecha_creacion) WHERE id_cuenta=$1::bigint AND tipo_token='VERIFICACION_CORREO' AND fecha_consumo IS NULL AND fecha_revocacion IS NULL`,[id]);
  }
  async correctPendingActivation(c:PoolClient,id:string,correo:string){
    const r=await c.query(`UPDATE seguridad.cuenta_personal SET correo_institucional=$2,correo_pendiente_verificacion=NULL,correo_verificado_en=NULL WHERE id_cuenta=$1::bigint AND estado_cuenta='PENDIENTE_ACTIVACION'`,[id,correo]);if(r.rowCount!==1)throw Error('Cuenta cambio');
    await c.query(`UPDATE seguridad.token_seguridad SET fecha_revocacion=greatest(clock_timestamp(),fecha_creacion) WHERE id_cuenta=$1::bigint AND fecha_consumo IS NULL AND fecha_revocacion IS NULL`,[id]);
  }
  async emailVerificationAccount(c:PoolClient,hash:string,correo:string){
    return (await c.query<{id:string;tokenId:string;hash:string;anterior:string}>(`SELECT cp.id_cuenta::text id,t.id_token::text "tokenId",cp.hash_contrasena hash,cp.correo_institucional anterior FROM seguridad.token_seguridad t JOIN seguridad.cuenta_personal cp USING(id_cuenta) WHERE t.hash_token=$1 AND t.tipo_token='VERIFICACION_CORREO' AND t.correo_destino=$2 AND cp.correo_pendiente_verificacion=$2 AND cp.estado_cuenta='ACTIVA' AND cp.correo_verificado_en IS NOT NULL AND t.fecha_consumo IS NULL AND t.fecha_revocacion IS NULL AND t.fecha_expiracion>clock_timestamp()`,[hash,correo])).rows[0];
  }
  async confirmEmail(c:PoolClient,id:string,tokenId:string,correo:string){
    const token=await c.query(`UPDATE seguridad.token_seguridad SET fecha_consumo=clock_timestamp() WHERE id_token=$1::bigint AND id_cuenta=$2::bigint AND tipo_token='VERIFICACION_CORREO' AND correo_destino=$3 AND fecha_consumo IS NULL AND fecha_revocacion IS NULL AND fecha_expiracion>clock_timestamp()`,[tokenId,id,correo]);if(token.rowCount!==1)return false;
    const account=await c.query(`UPDATE seguridad.cuenta_personal SET correo_institucional=$2,correo_pendiente_verificacion=NULL,correo_verificado_en=greatest(clock_timestamp(),fecha_creacion) WHERE id_cuenta=$1::bigint AND estado_cuenta='ACTIVA' AND correo_pendiente_verificacion=$2`,[id,correo]);if(account.rowCount!==1)throw Error('Cuenta cambio');
    await c.query(`UPDATE seguridad.sesion_usuario SET fecha_revocacion=greatest(clock_timestamp(),fecha_inicio),motivo_revocacion='CAMBIO_CORREO' WHERE id_cuenta=$1::bigint AND fecha_cierre IS NULL AND fecha_revocacion IS NULL`,[id]);
    await c.query(`UPDATE seguridad.token_seguridad SET fecha_revocacion=greatest(clock_timestamp(),fecha_creacion) WHERE id_cuenta=$1::bigint AND fecha_consumo IS NULL AND fecha_revocacion IS NULL`,[id]);return true;
  }

  async photoReference(c:PoolClient,id:string){return (await c.query<{referencia:string|null}>(`SELECT referencia_fotografia referencia FROM seguridad.cuenta_personal WHERE id_cuenta=$1::bigint AND estado_cuenta='ACTIVA'`,[id])).rows[0]?.referencia??null;}
  async setPhotoReference(c:PoolClient,id:string,referencia:string|null){const r=await c.query(`UPDATE seguridad.cuenta_personal SET referencia_fotografia=$2 WHERE id_cuenta=$1::bigint AND estado_cuenta='ACTIVA'`,[id,referencia]);if(r.rowCount!==1)throw Error('Cuenta cambio');}

}
