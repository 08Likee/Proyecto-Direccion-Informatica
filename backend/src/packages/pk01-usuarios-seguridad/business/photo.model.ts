// Profile photos are intentionally smaller than institutional documents.
export const MAX_PHOTO=2_000_000;
const validDimensions=(w:number,h:number)=>w>0&&h>0&&w<=4096&&h<=4096&&w*h<=16_000_000;
export type PhotoMime='image/png'|'image/jpeg';
export type PhotoMeta={referencia:string;hash:string;tamano:number;mime:PhotoMime};
const ref=/^beta-privado:[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/;
// Structural checks, not a full image decoder or malware scanner.
export function photoMime(bytes:unknown):PhotoMime|undefined{
 if(!Buffer.isBuffer(bytes)||bytes.length<33||bytes.length>MAX_PHOTO)return;
 if(bytes.subarray(0,8).equals(Buffer.from([137,80,78,71,13,10,26,10]))){
  if(bytes.readUInt32BE(8)!==13||bytes.toString('ascii',12,16)!=='IHDR'||!validDimensions(bytes.readUInt32BE(16),bytes.readUInt32BE(20)))return;
  let i=8,hasData=false;while(i+12<=bytes.length){const len=bytes.readUInt32BE(i),type=bytes.toString('ascii',i+4,i+8);if(len>bytes.length-i-12||! /^[A-Za-z]{4}$/.test(type))return; if(type==='IDAT'&&len>0)hasData=true;if(type==='IEND')return len===0&&i+12===bytes.length&&hasData?'image/png':undefined;i+=len+12;}return;
 }
 if(bytes[0]!==255||bytes[1]!==216||bytes.at(-2)!==255||bytes.at(-1)!==217)return;
 let i=2,dimensions=false;
 while(i+4<=bytes.length){if(bytes[i++]!==255)return;while(bytes[i]===255)i++;const marker=bytes[i++];if(marker===0xd9||marker===0x00||i+2>bytes.length)return;const len=bytes.readUInt16BE(i);if(len<2||i+len>bytes.length)return;
  if([0xc0,0xc1,0xc2].includes(marker)){if(len<8||!validDimensions(bytes.readUInt16BE(i+5),bytes.readUInt16BE(i+3)))return;dimensions=true;}
  if(marker===0xda)return dimensions&&len>=6&&i+len<bytes.length-2?'image/jpeg':undefined;i+=len;
 }
}
export function photoMetadata(v:unknown):PhotoMeta|undefined{
 if(typeof v!=='string'||v.length>300)return;try{const m=JSON.parse(v);if(!m||Object.keys(m).length!==4||typeof m.referencia!=='string'||!ref.test(m.referencia)||typeof m.hash!=='string'||! /^[0-9a-f]{64}$/.test(m.hash)||!Number.isSafeInteger(m.tamano)||m.tamano<33||m.tamano>MAX_PHOTO||!['image/png','image/jpeg'].includes(m.mime))return;return m as PhotoMeta;}catch{return;}
}
