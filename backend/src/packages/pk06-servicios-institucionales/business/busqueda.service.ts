import {BadRequestException,ForbiddenException,Injectable,NotFoundException} from '@nestjs/common';
import {AccessService} from '../../pk01-usuarios-seguridad/business/access.service';
import {BusquedaRepository} from '../data/busqueda.repository';
import type {FuenteBusqueda} from '../data/busqueda.repository';
import {ambitoValido,ambitosPermitidos,BUSCAR,config,filtrosBusqueda,permiteDocumento,referenciaValida} from './busqueda.model';
import type {AmbitoBusqueda} from './busqueda.model';
// Downloads are delegated to their existing, context-specific, audited endpoints.
export function rutaOriginal(f:FuenteBusqueda):string|null{
 if(!f.archivo||!f.descargable)return null;
 const id=f.id,a=f.archivo;
 switch(f.ambito){
  case 'correspondencia':case 'especial':case 'tramite':return `archivos/${f.ambito}/${id}/${a}`;
  case 'profesionales':case 'docentes':case 'eventos':return `${f.ambito}/${id}/archivos/${a}`;
  case 'ambientes':return `ambientes/solicitudes/${id}/archivos/${a}`;
  case 'poa':return `poa/${id}/fuente/${a}`;
  case 'actividad':return f.padre?`poa/${f.padre}/actividades/${id}/evidencias/${a}`:null;
  case 'titulacion':case 'investigacion':return `antecedentes/${f.ambito}/${id}/archivos/${a}`;
  case 'publicaciones':return `servicios/publicaciones/${id}/adjuntos/${a}`;
 }
}
@Injectable()
export class BusquedaService{
 constructor(private readonly access:AccessService,private readonly repo:BusquedaRepository){}
 catalogo(a:unknown){return this.access.withPermissionContext(a,BUSCAR,async(c,_actor,p)=>{const allowed=ambitosPermitidos(p);const periods=allowed.some(k=>config(k).periodo)?await this.repo.periodos(c):[];return {periodos:periods.slice(0,1000),periodosLimitados:periods.length>1000,ambitos:allowed.map(k=>({id:k,documentos:permiteDocumento(k,p),tipos:config(k).tipos??[],tipoLibre:config(k).tipoLibre??false,estados:config(k).estados??[],modalidades:config(k).modalidades??[],gestion:config(k).gestion,periodo:config(k).periodo??false,fechas:config(k).fechas})),semantica:false,contenidoDocumentalIndexado:false};});}
 buscar(a:unknown,q:unknown){return this.access.withPermissionContext(a,BUSCAR,async(c,actor,p)=>{const f=filtrosBusqueda(q);if(!f)throw new BadRequestException('Criterios de búsqueda inválidos o no compatibles con el ámbito');const permitted=ambitosPermitidos(p);if(f.ambito!=='todos'&&!permitted.includes(f.ambito))throw new ForbiddenException('Ámbito no autorizado');const scopes=permitted.filter(k=>f.ambito==='todos'||k===f.ambito).map(k=>({ambito:k,documentos:permiteDocumento(k,p)}));if(f.clase==='documento'&&!scopes.some(s=>s.documentos))throw new ForbiddenException('Búsqueda documental no autorizada');if(f.periodo&&!await this.repo.periodo(c,f.periodo))throw new BadRequestException('Periodo no disponible');const rows=scopes.length?await this.repo.buscar(c,scopes,f):[];await this.repo.audit(c,actor,'BUSCAR_INFORMACION',null,null,null);return {resultados:rows.slice(0,25),pagina:f.pagina,haySiguiente:rows.length>25&&f.pagina<500,limitado:rows.length>25&&f.pagina===500,semantica:false,contenidoDocumentalIndexado:false};});}
 fuente(a:unknown,k:unknown,id:unknown,q:unknown){return this.access.withPermissionContext(a,BUSCAR,async(c,actor,p)=>{if(!q||typeof q!=='object'||Array.isArray(q)||Object.keys(q).some(x=>x!=='archivo'))throw new BadRequestException('Referencia inválida');const archivo=(q as Record<string,unknown>).archivo??null;if(!referenciaValida(k,id,archivo)||!ambitoValido(k))throw new BadRequestException('Referencia inválida');if(!ambitosPermitidos(p).includes(k)||archivo!==null&&!permiteDocumento(k,p))throw new ForbiddenException('Fuente no autorizada');const found=await this.repo.fuente(c,{ambito:k,documentos:permiteDocumento(k,p)},id as string,archivo as string|null);if(!found)throw new NotFoundException('Fuente no disponible o vínculo retirado');await this.repo.audit(c,actor,'ABRIR_FUENTE_BUSQUEDA',k,found.id,found.archivo);return {fuente:found,rutaDescarga:rutaOriginal(found),contenidoDocumentalIndexado:false};});}
}
