import { BadRequestException,ConflictException,Injectable,NotFoundException,ServiceUnavailableException } from '@nestjs/common';
import type { PoolClient } from 'pg';
import { AccessService } from '../../pk01-usuarios-seguridad/business/access.service';
import { ArchivosRepository } from '../data/archivos.repository';
import type { Ambito } from '../data/archivos.repository';
import { CorrespondenciaRepository } from '../data/correspondencia.repository';
import { SolicitudesRepository } from '../data/solicitudes.repository';
import { READ,WRITE } from './correspondencia.model';
import { categoria,idValido,permisos } from './solicitudes.model';
import { ARCHIVO_CORRESPONDENCIA,detectarArchivo,leerNombre } from './archivos.model';
import {REUSE_PERMISSION,reuseRequest} from './reutilizacion.model';
@Injectable()
export class ArchivosService {
 constructor(private readonly access:AccessService,private readonly repo:ArchivosRepository,private readonly corr:CorrespondenciaRepository,private readonly sol:SolicitudesRepository){}
 private scope(k:unknown):Ambito{if(k!=='correspondencia'&&!categoria(k))throw new NotFoundException('Apartado no disponible');return k;}
 private rights(k:Ambito,write:boolean){if(k==='correspondencia')return [READ,ARCHIVO_CORRESPONDENCIA,...(write?[WRITE]:[])];const p=permisos(k);return [p.leer,p.documentos,...(write?[p.corregir]:[])];}
 private async record(c:PoolClient,k:Ambito,id:unknown,write=false){if(!idValido(id))throw new BadRequestException('Identificador inválido');if(k==='correspondencia'){if(!await this.corr.record(c,id))throw new NotFoundException('Registro no disponible');}else{const r=await this.sol.find(c,k,id);if(!r)throw new NotFoundException('Registro no disponible');if(write&&r.estado!=='PENDIENTE')throw new ConflictException('Expediente resuelto: respaldos conservados');}return id;}
 list(a:unknown,kind:unknown,id:unknown){const k=this.scope(kind);return this.access.withPermission(a,this.rights(k,false),async(c,actor)=>{const r=await this.record(c,k,id);const rows=await this.repo.list(c,k,r);await this.repo.audit(c,k,actor,r,'CONSULTAR_ARCHIVOS',null);return {archivos:rows.slice(0,500),limitado:rows.length>500};});}
 upload(a:unknown,kind:unknown,id:unknown,n:unknown,confirm:unknown,body:unknown){const k=this.scope(kind);return this.access.withPermission(a,this.rights(k,true),async(c,actor)=>{const r=await this.record(c,k,id,true);const name=leerNombre(n);const doc=name&&detectarArchivo(name,body);if(confirm!=='true'||!doc)throw new BadRequestException('Archivo no admitido o falta confirmación');const archivo=await this.repo.insert(c,k,r,doc);await this.repo.audit(c,k,actor,r,'ADJUNTAR_ARCHIVO',archivo);return {id:archivo};});}
 reuse(a:unknown,kind:unknown,id:unknown,body:unknown){
  if(kind!=='correspondencia')throw new NotFoundException('Apartado no disponible');
  return this.access.withPermission(a,[...this.rights('correspondencia',true),REUSE_PERMISSION],async(c,actor)=>{
   const v=reuseRequest(body,id);if(!v||!idValido(id))throw new BadRequestException('Vínculo o confirmación inválidos');
   const dest=await this.record(c,'correspondencia',id,true);await this.record(c,'correspondencia',v.origen);
   let original;try{original=await this.repo.read(c,'correspondencia',v.origen,v.archivo);}catch{throw new ServiceUnavailableException('Original no disponible o alterado');}
   if(!original)throw new NotFoundException('Archivo no disponible');
   if(!await this.repo.reuse(c,v.origen,dest,v.archivo))throw new ConflictException('Vínculo no disponible o ya registrado');
   await this.repo.auditReuse(c,actor,v.origen,dest,v.archivo,v.motivo);return {id:v.archivo};
  });
 }
 download(a:unknown,kind:unknown,id:unknown,file:unknown){const k=this.scope(kind);return this.access.withPermission(a,this.rights(k,false),async(c,actor)=>{const r=await this.record(c,k,id);if(!idValido(file))throw new BadRequestException('Identificador inválido');let doc;try{doc=await this.repo.read(c,k,r,file);}catch{throw new ServiceUnavailableException('No se pudo recuperar el original íntegro');}if(!doc)throw new NotFoundException('Archivo no disponible');await this.repo.audit(c,k,actor,r,'DESCARGAR_ARCHIVO',file);return doc;});}
}
