import { photoMime, photoMetadata } from './photo.model';
import { PrivateFiles } from '../../../infrastructure/storage/private-files';
import { parseEmailChange, parseEmailVerification, EMAIL_SECONDS, EMAIL_TOKEN } from './email.model';
import { parseTransfer, transferRequiresDirector } from './transfer.model';
import { BadRequestException, NotFoundException, ConflictException, ForbiddenException, HttpException, Injectable, ServiceUnavailableException, UnauthorizedException } from '@nestjs/common';
import { PoolClient } from 'pg';
import { databaseDiagnostic } from '../../../infrastructure/database/database-diagnostic';
import { AccessRepository, Perfil } from '../data/access.repository';
import { bearer, cambioCredencial, crearHash, correoValido, credencialValida, idiomaValido, LimiteIntentos, nombreValido, nuevaCredencialValida, nuevoToken, objetoExacto, SESSION_SECONDS, temaValido, tokenHash, verificarHash } from './access.model';
import { accountFilters, canReadAccounts } from './access.model';
import { auditFilters, auditId, canReadAudit, auditScopes } from './audit.model';
import { canAdminRoles, parseRoleCreate, parseRolePermissions, roleId, samePermissions, allowedPermissions, editableRole } from './roles.model';
import { canWriteStaff, staffId, parseStaffChange, sameStaff, assignableRoles, initialStaffRoles, ROLE_WRITE } from './staff.model';
import { parseNewStaff, confirmed, parseRecovery, parseRedemption, invitationSeconds, type InvitationType } from './invitation.model';
import { securityMailAvailable, deliverSecurityMail, type SecurityDelivery } from '../../../infrastructure/mail/security-mail';
@Injectable()
export class AccessService {
  private readonly limit = new LimiteIntentos();
  private readonly passwordLimit = new LimiteIntentos();
  private readonly ipLimit = new LimiteIntentos(30);
  private active=0;
  private readonly photos=new PrivateFiles();
  private readonly invitationLimit=new LimiteIntentos(4);
  private readonly redemptionLimit=new LimiteIntentos(12);
  constructor(private readonly repo:AccessRepository) {}
  private async tx<T>(fn:(c:PoolClient)=>Promise<T>,stage:()=>string=()=> 'operacion_privada'):Promise<T>{try{return await this.repo.tx(fn);}catch(e){if(e instanceof HttpException)throw e;console.error(databaseDiagnostic(stage(),e));throw new ServiceUnavailableException('Acceso institucional no disponible');}}
  async login(body:unknown, ip:string) {
    if(!objetoExacto(body,['correo','contrasena']) || !correoValido(body.correo) || !credencialValida(body.contrasena)) throw new BadRequestException('Credenciales inválidas');
    const correo=body.correo.trim().toLowerCase(); const password=body.contrasena;
    const key=tokenHash(correo);
    if(!this.ipLimit.admitir(ip) || !this.limit.admitir(key) || this.active>=4) throw new HttpException('Demasiados intentos; reintente más tarde',429);
    this.active++;
    try {
      const cuenta=await this.repo.cuenta(correo);
      const ok=await verificarHash(password,cuenta?.estado==='ACTIVA'&&cuenta.verificado?cuenta.hash:null);
      const token=nuevoToken();
      let stage='abrir_sesion';
      const perfil=await this.tx(async c=>{
        if(!ok || !cuenta || !await this.repo.abrir(c,cuenta,tokenHash(token),SESSION_SECONDS)) {stage='auditar_login_fallido';await this.repo.auditar(c,'INICIO_SESION','FALLIDO',null);return undefined;}
        stage='leer_perfil';
        const p=await this.repo.perfil(c,tokenHash(token));
        if(!p){console.error('[DB-BETA] etapa=leer_perfil codigo=PERFIL_AUSENTE');throw new Error('No se pudo verificar sesión creada');}
        stage='auditar_login_exitoso';await this.repo.auditar(c,'INICIO_SESION','EXITOSO',p.id);stage='confirmar_login';return p;
      },()=>stage);
      if(!perfil)throw new UnauthorizedException('Credenciales o acceso no válidos');
      this.limit.limpiar(key);return {token,perfil};
    } finally {this.active--;}
  }
  private hash(header:unknown){const token=bearer(header);if(!token)throw new UnauthorizedException('Sesión no válida');return tokenHash(token);}
  private async own<T>(header:unknown, fn:(c:PoolClient,p:Perfil,hash:string)=>Promise<T>):Promise<T>{const hash=this.hash(header);return this.tx(async c=>{const p=await this.repo.perfil(c,hash);if(!p)throw new UnauthorizedException('Sesión no válida');return fn(c,p,hash);});}
  // Contrato transversal: autorización efectiva y operación atómica bajo el cerrojo M01.
  withPermissionContext<T>(header:unknown,required:string,work:(c:PoolClient,actor:string,permisos:readonly string[])=>Promise<T>):Promise<T>{return this.own(header,async(c,p)=>{if(!p.permisos.includes(required))throw new ForbiddenException('Operación no autorizada');return work(c,p.id,p.permisos);});}
  withPermission<T>(header:unknown,required:readonly string[],work:(c:PoolClient,actor:string)=>Promise<T>):Promise<T>{return this.own(header,async(c,p)=>{if(!required.length||!required.every(code=>p.permisos.includes(code)))throw new ForbiddenException('Operación no autorizada');return work(c,p.id);});}
  perfil(header:unknown){return this.own(header,async(_c,p)=>p);}
  cerrar(header:unknown){return this.own(header,async(c,p,hash)=>{await this.repo.cerrar(c,hash);await this.repo.auditar(c,'CIERRE_SESION','EXITOSO',p.id);return {cerrada:true};});}
  preferencias(header:unknown,body:unknown){if(!objetoExacto(body,['idioma','tema'])||!idiomaValido(body.idioma)||!temaValido(body.tema))throw new BadRequestException('Preferencias inválidas');const {idioma,tema}=body;return this.own(header,async(c,p,hash)=>{await this.repo.preferencias(c,p.id,idioma as string,tema as string);await this.repo.auditar(c,'CAMBIO_PREFERENCIAS','EXITOSO',p.id);return this.repo.perfil(c,hash);});}
  nombre(header:unknown,body:unknown){if(!objetoExacto(body,['nombreVisible'])||!nombreValido(body.nombreVisible))throw new BadRequestException('Nombre visible inválido');const nombre=body.nombreVisible.trim();return this.own(header,async(c,p,hash)=>{await this.repo.nombre(c,p.id,nombre);await this.repo.auditar(c,'CAMBIO_NOMBRE_VISIBLE','EXITOSO',p.id);return this.repo.perfil(c,hash);});}
  async cambiarContrasena(header:unknown,body:unknown) {
    const cambio=cambioCredencial(body);if(!cambio)throw new BadRequestException('Nueva credencial no válida o confirmación distinta');
    const result=await this.own(header,async(c,p)=>{
      if(!this.passwordLimit.admitir(p.id)||this.active>=4)throw new HttpException('Demasiados intentos; reintente más tarde',429);
      this.active++;
      try {
        const anterior=await this.repo.hashActual(c,p.id);
        if(!anterior||!await verificarHash(cambio.actual,anterior)) {
          await this.repo.auditar(c,'CAMBIO_CONTRASENA','FALLIDO',p.id);return false;
        }
        const hash=await crearHash(cambio.nueva);
        await this.repo.cambiarHash(c,p.id,anterior,hash);
        await this.repo.auditar(c,'CAMBIO_CONTRASENA','EXITOSO',p.id);
        return true;
      } finally {this.active--;}
    });
    if(!result)throw new ForbiddenException('No se pudo verificar la contraseña actual');
    return {actualizada:true,requiereInicioSesion:true};
  }
  consultarCuentas(header:unknown,query:unknown) {
    return this.own(header,async(c,p)=>{
      if(!canReadAccounts(p))throw new ForbiddenException('Operación no autorizada');
      const f=accountFilters(query);if(!f)throw new BadRequestException('Filtros inválidos');
      const roles=await this.repo.rolesCatalogo(c);
      if(f.rol&&!roles.some(r=>r.codigo===f.rol))throw new BadRequestException('Rol no disponible');
      const listado=await this.repo.cuentas(c,f);
      await this.repo.auditar(c,'CONSULTAR_CUENTAS','EXITOSO',p.id,'CU01_CONSULTA_BETA');
      return {...listado,roles};
    });
  }
  consultarAuditoria(header:unknown,query:unknown) {
    return this.own(header,async(c,p)=>{
      if(!canReadAudit(p))throw new ForbiddenException('Operación no autorizada');
      const f=auditFilters(query);if(!f)throw new BadRequestException('Filtros inválidos');
      const scopes=auditScopes(p);if(f.modulo&&!scopes.some(m=>m===f.modulo))throw new ForbiddenException('Ámbito no autorizado');
      const actores=await this.repo.auditActors(c,scopes);
      if(f.actor&&f.actor!=='DESCONOCIDO'&&!actores.some(a=>a.id===f.actor))throw new BadRequestException('Filtro no disponible');
      return {...await this.repo.auditEvents(c,f,scopes),actores,modulos:scopes};
    });
  }
  detalleAuditoria(header:unknown,id:unknown) {
    return this.own(header,async(c,p)=>{
      if(!canReadAudit(p))throw new ForbiddenException('Operación no autorizada');
      if(!auditId(id))throw new BadRequestException('Identificador inválido');
      const evento=await this.repo.auditEvent(c,id,auditScopes(p));
      if(!evento)throw new ForbiddenException('Evento no disponible');
      await this.repo.auditDetailAccess(c,p.id,id);
      return evento;
    });
  }

  consultarRoles(header:unknown) {
    return this.own(header,async(c,p)=>{
      if(!canAdminRoles(p))throw new ForbiddenException('Operación no autorizada');
      const roles=await this.repo.managedRoles(c),permisos=await this.repo.rolePermissions(c);
      await this.repo.auditRole(c,p.id,'CONSULTAR_ROLES',null,null,null);
      return {roles,permisos};
    });
  }
  crearRol(header:unknown,body:unknown) {
    return this.own(header,async(c,p)=>{
      if(!canAdminRoles(p))throw new ForbiddenException('Operación no autorizada');
      const data=parseRoleCreate(body);if(!data)throw new BadRequestException('Datos del rol no válidos');
      if(!allowedPermissions(data.permisos,await this.repo.rolePermissions(c)))throw new BadRequestException('Permisos no disponibles o reservados');
      let id:string;
      try{id=await this.repo.createManagedRole(c,data.nombre,data.descripcion);}catch(e){if((e as {code?:string})?.code==='23505')throw new ConflictException('El nombre de rol ya existe');throw e;}
      await this.repo.replaceManagedPermissions(c,id,data.permisos);
      await this.repo.auditRole(c,p.id,'CREAR_ROL',id,null,data);
      return {id};
    });
  }
  modificarPermisosRol(header:unknown,id:unknown,body:unknown) {
    return this.own(header,async(c,p)=>{
      if(!canAdminRoles(p))throw new ForbiddenException('Operación no autorizada');
      const data=parseRolePermissions(body);if(!roleId(id)||!data)throw new BadRequestException('Datos no válidos');
      const rol=(await this.repo.managedRoles(c)).find(r=>r.id===id);
      if(!rol||!editableRole(rol))throw new ForbiddenException('Rol no configurable');
      if(!samePermissions(rol.permisos,data.anteriores))throw new ConflictException('Los permisos cambiaron; volver a consultar');
      if(!allowedPermissions(data.permisos,await this.repo.rolePermissions(c)))throw new BadRequestException('Permisos no disponibles o reservados');
      if(!samePermissions(rol.permisos,data.permisos)){
        await this.repo.replaceManagedPermissions(c,id,data.permisos);
        await this.repo.auditRole(c,p.id,'MODIFICAR_PERMISOS_ROL',id,{permisos:rol.permisos},{permisos:data.permisos});
      }
      return {id,actualizado:true};
    });
  }

  staffOptions(header:unknown,id:unknown){return this.own(header,async(c,p)=>{
    if(!canReadAccounts(p)||(!canWriteStaff(p)&&!canWriteStaff(p,ROLE_WRITE)))throw new ForbiddenException('Operación no autorizada');
    if(!staffId(id))throw new BadRequestException('Identificador inválido');
    const cuenta=await this.repo.staffSnapshot(c,id);if(!cuenta)throw new ForbiddenException('Cuenta no disponible');
    return {cuenta,roles:await this.repo.staffRoles(c),editar:canWriteStaff(p),asignar:canWriteStaff(p,ROLE_WRITE)};
  });}
  changeStaff(header:unknown,id:unknown,body:unknown){return this.own(header,async(c,p)=>{
    if(!canReadAccounts(p))throw new ForbiddenException('Operación no autorizada');
    const data=parseStaffChange(body);if(!staffId(id)||!data)throw new BadRequestException('Datos o confirmación inválidos');
    if(!canWriteStaff(p,data.accion==='ROLES'?ROLE_WRITE:undefined))throw new ForbiddenException('Operación no autorizada');
    const actual=await this.repo.staffSnapshot(c,id);if(!actual)throw new ForbiddenException('Cuenta no disponible');
    if(!sameStaff(actual,data.anterior))throw new ConflictException('La cuenta cambió; volver a consultar');
    if(actual.protegido&&data.accion!=='IDENTIFICADOR')throw new ForbiddenException('Cuenta con titularidad protegida');
    const catalog=await this.repo.staffRoles(c);
    let action:string;
    try {
      if(data.accion==='IDENTIFICADOR'){await this.repo.staffIdentifier(c,id,data.identificador);action='RECTIFICAR_IDENTIFICADOR';}
      else if(data.accion==='ESTADO'){
        if(data.estado==='ACTIVA'&&!assignableRoles(actual.roles,catalog))throw new ConflictException('La cuenta no tiene roles vigentes válidos');
        await this.repo.staffState(c,id,data.estado);action=data.estado==='ACTIVA'?'REACTIVAR_CUENTA':'DESACTIVAR_CUENTA';
      } else {
        if(!assignableRoles(data.roles,catalog))throw new BadRequestException('Roles no asignables');
        await this.repo.staffAssignments(c,id,data.roles);action='MODIFICAR_ASIGNACIONES';
      }
    }catch(e){if((e as {code?:string})?.code==='23505')throw new ConflictException('Identificador duplicado');throw e;}
    const after=await this.repo.staffSnapshot(c,id);if(!after)throw new Error('Cuenta no disponible después del cambio');
    await this.repo.auditStaff(c,p.id,id,action,actual,after);return {actualizada:true};
  });}

  private async deliverInvitation(id:string,correo:string,tipo:InvitationType|typeof EMAIL_TOKEN,token:string,actor:string|null){
    // Revalidar el enlace y su destino antes de entregarlo. No almacenar el token en claro.
    const hash=tokenHash(token);
    if(!await this.tx(c=>this.repo.invitationDeliverable(c,id,correo,tipo,hash)))return 'FALLIDA';
    const result:SecurityDelivery=await deliverSecurityMail({correo,tipo,token});
    await this.tx(async c=>{
      if(result==='FALLIDA'||result==='INCIERTA')await this.repo.revokeInvitation(c,hash);
      await this.repo.auditInvitation(c,id,actor,tipo,result);
    });
    return result;
  }
  createStaff(header:unknown,body:unknown){
    return this.own(header,async(c,p)=>{
      if(!canWriteStaff(p))throw new ForbiddenException('Operación no autorizada');
      const data=parseNewStaff(body);if(!data)throw new BadRequestException('Datos de alta no válidos');
      if(!securityMailAvailable())throw new ServiceUnavailableException('Canal de seguridad no configurado');
      const roles=initialStaffRoles(data.rol,await this.repo.staffRoles(c));if(!roles)throw new BadRequestException('Rol inicial no asignable');
      let id:string;try{id=await this.repo.createStaff(c,data,roles);}catch(e){if((e as {code?:string})?.code==='23505')throw new ConflictException('Correo o identificador ya registrado');throw e;}
      const token=nuevoToken();await this.repo.issueInvitation(c,id,data.correo,'ACTIVACION',tokenHash(token),invitationSeconds('ACTIVACION'));
      await this.repo.auditStaff(c,p.id,id,'CREAR_CUENTA',null,{...data,roles,estado:'PENDIENTE_ACTIVACION'});
      return {id,correo:data.correo,token,actor:p.id};
    }).then(async r=>({id:r.id,estado:'PENDIENTE_ACTIVACION',invitacion:await this.deliverInvitation(r.id,r.correo,'ACTIVACION',r.token,r.actor)}));
  }
  resendInvitation(header:unknown,id:unknown,body:unknown){
    return this.own(header,async(c,p)=>{
      if(!canWriteStaff(p))throw new ForbiddenException('Operación no autorizada');
      if(!staffId(id)||!confirmed(body))throw new BadRequestException('Confirmación requerida');
      if(!securityMailAvailable())throw new ServiceUnavailableException('Canal de seguridad no configurado');
      if(!this.invitationLimit.admitir('inv:'+id))throw new HttpException('Demasiados intentos',429);
      const account=await this.repo.invitationAccount(c,'id',id);if(!account||account.estado!=='PENDIENTE_ACTIVACION')throw new ConflictException('Cuenta no pendiente');
      const token=nuevoToken();await this.repo.issueInvitation(c,id,account.correo,'ACTIVACION',tokenHash(token),invitationSeconds('ACTIVACION'));
      return {id,correo:account.correo,token,actor:p.id};
    }).then(async r=>({id:r.id,invitacion:await this.deliverInvitation(r.id,r.correo,'ACTIVACION',r.token,r.actor)}));
  }
  async recoverAccess(body:unknown,ip:string){
    const start=performance.now();
    const correo=parseRecovery(body);if(!correo)throw new BadRequestException('Solicitud inválida');
    if(!securityMailAvailable())throw new ServiceUnavailableException('Canal de seguridad no configurado');
    if(!this.invitationLimit.admitir('ip:'+ip)||!this.invitationLimit.admitir('rec:'+tokenHash(correo)))throw new HttpException('Demasiados intentos',429);
    const r=await this.tx(async c=>{
      const account=await this.repo.invitationAccount(c,'correo',correo);if(!account||account.estado!=='ACTIVA'||!account.verificado)return;
      const token=nuevoToken();await this.repo.issueInvitation(c,account.id,account.correo,'RECUPERACION',tokenHash(token),invitationSeconds('RECUPERACION'));
      return {id:account.id,correo:account.correo,token};
    });
    if(r){try{await this.deliverInvitation(r.id,r.correo,'RECUPERACION',r.token,null);}catch{console.warn('[DB-BETA] etapa=auditar_recuperacion codigo=FALLO');}}
    // El canal remoto puede tardar varios segundos. Reducir diferencias observables entre cuentas.
    if(process.env.DI_BETA_SECURITY_MAIL==='1')await new Promise<void>(resolve=>setTimeout(resolve,Math.max(0,10000-(performance.now()-start))));
    return {solicitudRecibida:true};
  }
  async redeemAccess(body:unknown,ip:string){
    const data=parseRedemption(body);if(!data||!nuevaCredencialValida(data.contrasena))throw new BadRequestException('Datos o credencial no válidos');
    if(!this.redemptionLimit.admitir(ip)||this.active>=4)throw new HttpException('Demasiados intentos',429);
    this.active++;
    try{
      const hash=await crearHash(data.contrasena);
      const id=await this.tx(async c=>{
        const id=await this.repo.redeemInvitation(c,data.tipo,tokenHash(data.token),data.correo,hash);
        if(id)await this.repo.auditar(c,data.tipo==='ACTIVACION'?'ACTIVAR_CUENTA':'RECUPERAR_CONTRASENA','EXITOSO',id);
        return id;
      });
      if(!id)throw new BadRequestException('Enlace inválido, vencido o no disponible');
      return {actualizada:true};
    }finally{this.active--;}
  }

  transferencias(header:unknown){return this.own(header,async(c,_p,hash)=>this.repo.consultarTransferencias(c,hash));}
  async operarTransferencia(header:unknown,body:unknown){
    const data=parseTransfer(body);if(!data)throw new BadRequestException('Solicitud de transferencia no válida');
    const result=await this.own(header,async(c,p,hash)=>{
      if(transferRequiresDirector(data.operacion)&&!canAdminRoles(p))throw new ForbiddenException('Operación no autorizada');
      if(!this.passwordLimit.admitir(p.id)||this.active>=4)throw new HttpException('Demasiados intentos; reintente más tarde',429);
      this.active++;
      try{
        if(!await verificarHash(data.actual,await this.repo.hashActual(c,p.id))){await this.repo.auditar(c,'TRANSFERENCIA_IDENTIDAD_FALLIDA','FALLIDO',p.id,'CU02_ROLES_BETA');return null;}
        try{return await this.repo.operarTransferencia(c,hash,data.operacion,data.id,data.correo,data.motivo);}
        catch(e){const code=(e as {code?:string})?.code;if(code==='42501')throw new ForbiddenException('Operación no autorizada');if(code==='23505'||code==='23514'||code==='23P01')throw new ConflictException('Transferencia no vigente o incompatible; vuelva a consultar');throw e;}
      }finally{this.active--;}
    });
    if(!result)throw new ForbiddenException('No se pudo verificar la contraseña actual');return result;
  }

  async changeEmail(header:unknown,id:unknown,body:unknown){
    const data=parseEmailChange(body);if(!staffId(id)||!data)throw new BadRequestException('Datos de rectificación inválidos');
    const result=await this.own(header,async(c,p)=>{
      if(!canReadAccounts(p)||!canWriteStaff(p))throw new ForbiddenException('Operación no autorizada');
      const actual=await this.repo.staffSnapshot(c,id);if(!actual||actual.estado==='INACTIVA')throw new ConflictException('Cuenta no disponible para rectificación');
      if(actual.correo!==data.anterior||actual.correoPendiente!==data.pendiente)throw new ConflictException('El correo cambió; volver a consultar');
      if(!this.invitationLimit.admitir('email:'+p.id))throw new HttpException('Demasiados intentos',429);
      if(data.operacion==='CANCELAR'){
        if(actual.estado!=='ACTIVA')throw new ConflictException('No existe verificación pendiente');
        await this.repo.setPendingEmail(c,id,null);await this.repo.auditStaff(c,p.id,id,'CANCELAR_CORREO',{correo:actual.correo,pendiente:actual.correoPendiente},{pendiente:null,motivo:data.motivo});return {cancelada:true as const};
      }
      if(!securityMailAvailable())throw new ServiceUnavailableException('Canal de seguridad no configurado');
      const token=nuevoToken(),tipo=actual.estado==='PENDIENTE_ACTIVACION'?'ACTIVACION':EMAIL_TOKEN;
      try{
        if(tipo==='ACTIVACION')await this.repo.correctPendingActivation(c,id,data.correo);else await this.repo.setPendingEmail(c,id,data.correo);
        await this.repo.issueInvitation(c,id,data.correo,tipo,tokenHash(token),EMAIL_SECONDS);
      }catch(e){if((e as {code?:string})?.code==='23505')throw new ConflictException('Correo registrado o reservado por otra cuenta');throw e;}
      await this.repo.auditStaff(c,p.id,id,'SOLICITAR_CORREO',{correo:actual.correo,pendiente:actual.correoPendiente},{correo:data.correo,motivo:data.motivo,tipo});
      return {cancelada:false,id,correo:data.correo,tipo,token,actor:p.id} as const;
    });
    if(result.cancelada)return {cancelada:true};
    const delivery=await this.deliverInvitation(result.id,result.correo,result.tipo,result.token,result.actor);
    return {cancelada:false,invitacion:delivery};
  }
  async verifyEmail(body:unknown,ip:string){
    const data=parseEmailVerification(body);if(!data)throw new BadRequestException('Datos de verificación inválidos');
    if(!this.redemptionLimit.admitir(ip)||!this.passwordLimit.admitir('correo:'+tokenHash(data.correo))||this.active>=4)throw new HttpException('Demasiados intentos',429);
    this.active++;
    try{
      const ok=await this.tx(async c=>{
        const account=await this.repo.emailVerificationAccount(c,tokenHash(data.token),data.correo);
        if(!await verificarHash(data.contrasena,account?.hash??null)||!account)return false;
        if(!await this.repo.confirmEmail(c,account.id,account.tokenId,data.correo))return false;
        await this.repo.auditStaff(c,account.id,account.id,'CONFIRMAR_CORREO',{correo:account.anterior},{correo:data.correo});return true;
      });
      if(!ok)throw new BadRequestException('Enlace o credencial inválidos');return {actualizada:true,requiereInicioSesion:true};
    }finally{this.active--;}
  }

  ownPhoto(header:unknown){return this.own(header,async(c,p)=>{
    const meta=photoMetadata(await this.repo.photoReference(c,p.id));if(!meta)throw new NotFoundException('Fotografía no disponible');
    const bytes=await this.photos.read(meta);if(photoMime(bytes)!==meta.mime)throw new ServiceUnavailableException('Fotografía no disponible');return {bytes,mime:meta.mime};
  });}
  savePhoto(header:unknown,confirmed:unknown,bytes:unknown){return this.own(header,async(c,p)=>{
    const mime=photoMime(bytes);if(confirmed!=='1'||!mime||!Buffer.isBuffer(bytes))throw new BadRequestException('Formato, tamaño o confirmación no válidos');
    const meta=await this.photos.save(bytes);await this.repo.setPhotoReference(c,p.id,JSON.stringify({...meta,mime}));await this.repo.auditar(c,'CAMBIO_FOTOGRAFIA','EXITOSO',p.id);return {actualizada:true};
  });}
  removePhoto(header:unknown,body:unknown){if(!confirmed(body))throw new BadRequestException('Confirmación requerida');return this.own(header,async(c,p)=>{
    if(await this.repo.photoReference(c,p.id)){await this.repo.setPhotoReference(c,p.id,null);await this.repo.auditar(c,'RETIRAR_FOTOGRAFIA','EXITOSO',p.id);}return {actualizada:true};
  });}

}
