import { deflateSync } from 'node:zlib';
import { resolve } from 'node:path';
export const PREFIX='B24';
export function acceptanceUrl(value,role){
 const u=new URL(value??'');
 if(!['postgres:','postgresql:'].includes(u.protocol)||u.hostname!=='127.0.0.1'||u.port!=='5433'||u.pathname!=='/direccion_informatica_pruebas'||u.username!==role||!u.password||u.search||u.hash)throw Error('Conexion de aceptacion invalida: se exige 127.0.0.1:5433 y rol dedicado');
 return u.toString();
}
export function acceptanceHome(home,local){if(!local||resolve(home).toLowerCase()!==resolve(local,'DI_Beta1_Aceptacion_Archivos').toLowerCase())throw Error('Perfil de almacenamiento de aceptacion no aislado');return resolve(home);}
export const types=['CASO_ESPECIAL','CAMBIO_CARRERA','CARRERA_PARALELA','CAMBIO_RESIDENCIA','EXENCION'];
const nameA=['Alba','Bruno','Clara','Dario','Elena','Fabian','Gabriela','Hugo','Ines','Javier'];
const nameB=['Prueba Albor','Prueba Bosque','Prueba Cielo','Prueba Duna','Prueba Estrella','Prueba Faro','Prueba Girasol','Prueba Horizonte','Prueba Isla','Prueba Jardin'];
export function studentPlan(){let n=0;return types.flatMap((tipo,t)=>Array.from({length:t===0?40:15},(_,i)=>{const pending=t===0?16:6,accepted=t===0?14:(t===4?6:5);const estado=i<pending?'PENDIENTE':i<pending+accepted?'ACEPTADO':'RECHAZADO';const index=n++;return {index,tipo,estado,periodIndex:estado==='PENDIENTE'?2+i%4:(i-pending)%2,registro:`B24-RU-${String(index+1).padStart(4,'0')}`,nombre:`${nameA[index%10]} ${nameB[Math.floor(index/10)]}`,modalidad:i%2?'VIRTUAL':'PRESENCIAL',digital:index%2===0};}));}
export function publicationPlan(){return [['COMUNICADO',10],['CRONOGRAMA',6],['TALLER',8],['EVENTO',8]].flatMap(([tipo,count])=>Array.from({length:count},(_,i)=>({tipo,i,titulo:`B24 PRUEBA - ${tipo} ${i+1}`,estado:i%4===0?'BORRADOR':i%4===1?'RETIRADA':'PUBLICADA'}))).map((r,index)=>({...r,digital:index<20}));}
const ascii=s=>String(s).normalize('NFD').replace(/\p{M}/gu,'').replace(/[^\x20-\x7e]/g,'?').replace(/[\\()]/g,'\\$&');
// A self-contained, one-page PDF with a visible disclaimer, standard font and correct byte offsets.
export function fixturePdf(title,lines){
 const line=(s,x,y,sz=11)=>`BT /F1 ${sz} Tf ${x} ${y} Td (${ascii(s)}) Tj ET\n`;
 let stream='0.07 0.20 0.36 rg 48 735 499 70 re f\n1 1 1 rg\n'+line('DIRECCION DE INFORMATICA - ESCENARIO FICTICIO',60,776,14)+line('Material de aceptacion Beta 1',60,753,11)+'0.7 0.08 0.08 rg\n'+line('DOCUMENTO DE PRUEBA - SIN VALIDEZ OFICIAL',48,700,16)+'0.12 0.16 0.23 rg\n'+line(title,48,660,14);
 let y=626;for(const text of lines){for(const part of String(text).match(/.{1,78}(?:\s|$)|.{1,78}/g)??[]){stream+=line(part.trim(),48,y);y-=19;}}
 stream+='0.7 0.08 0.08 rg\n'+line('No constituye solicitud, comunicacion ni autorizacion real.',48,75,10);
 const objs=['<< /Type /Catalog /Pages 2 0 R >>','<< /Type /Pages /Kids [3 0 R] /Count 1 >>','<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] /Resources << /Font << /F1 5 0 R >> >> /Contents 4 0 R >>',`<< /Length ${Buffer.byteLength(stream)} >>\nstream\n${stream}endstream`,'<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>'];
 let pdf='%PDF-1.4\n';const offsets=[];for(const [i,o] of objs.entries()){offsets.push(Buffer.byteLength(pdf));pdf+=`${i+1} 0 obj\n${o}\nendobj\n`;}const start=Buffer.byteLength(pdf);pdf+=`xref\n0 6\n0000000000 65535 f \n${offsets.map(x=>String(x).padStart(10,'0')+' 00000 n \n').join('')}trailer\n<< /Size 6 /Root 1 0 R >>\nstartxref\n${start}\n%%EOF\n`;return Buffer.from(pdf);
}
const crc=b=>{let c=0xffffffff;for(const v of b){c^=v;for(let j=0;j<8;j++)c=(c>>>1)^((c&1)?0xedb88320:0);}return (c^0xffffffff)>>>0;};
const chunk=(tag,data)=>{const t=Buffer.concat([Buffer.from(tag),data]),head=Buffer.alloc(4),tail=Buffer.alloc(4);head.writeUInt32BE(data.length);tail.writeUInt32BE(crc(t));return Buffer.concat([head,t,tail]);};
// Synthetic geometric chart, never a real person's image.
export function fixturePng(index){const w=320,h=200,raw=Buffer.alloc(h*(1+w*3));for(let y=0;y<h;y++)for(let x=0;x<w;x++){const p=y*(1+w*3)+1+x*3;const band=(Math.floor(x/40)+Math.floor(y/40)+index)%3;const color=[[24,59,97],[89,158,207],[230,239,247]][band];raw.set(color,p);}const head=Buffer.alloc(13);head.writeUInt32BE(w);head.writeUInt32BE(h,4);head[8]=8;head[9]=2;return Buffer.concat([Buffer.from([137,80,78,71,13,10,26,10]),chunk('IHDR',head),chunk('tEXt',Buffer.from(`Description\0B24 PRUEBA FICTICIA ${index}`)),chunk('IDAT',deflateSync(raw)),chunk('IEND',Buffer.alloc(0))]);}
