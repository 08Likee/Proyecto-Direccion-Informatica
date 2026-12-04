// UI-only checks. The server remains authoritative for all permissions,
// document content, versions and concurrent occupancy.
export type CivilInterval = {inicio:string;fin:string};
export type OccupancyReview = {ambiente:string;intervalo:CivilInterval;conflicto:boolean;sello:string};
export function canonicalCivil(value:string):string|null {
 if(!/^\d{4}-\d{2}-\d{2}T(?:[01]\d|2[0-3]):[0-5]\d(?::[0-5]\d(?:\.\d{6})?)?$/.test(value))return null;
 const day=value.slice(0,10),parsed=new Date(day+'T00:00:00Z');
 if(day.startsWith('0000')||!Number.isFinite(parsed.getTime())||parsed.toISOString().slice(0,10)!==day)return null;
 return value.length===16?value+':00.000000':value.length===19?value+'.000000':value;
}
export function validInterval(value:CivilInterval):boolean {
 const start=canonicalCivil(value.inicio),end=canonicalCivil(value.fin);
 return !!start&&!!end&&start<end;
}
export function reviewMatches(review:OccupancyReview|null,room:string,interval:CivilInterval):boolean {
 return !!review&&!!room&&validInterval(interval)&&review.ambiente===room&&/^[a-f0-9]{64}$/.test(review.sello)&&canonicalCivil(review.intervalo.inicio)===canonicalCivil(interval.inicio)&&canonicalCivil(review.intervalo.fin)===canonicalCivil(interval.fin);
}
export function validText(value:string,max:number):boolean {
 return value.trim().length>0&&[...value.trim()].length<=max&&!/[\p{Cc}\p{Cf}]/u.test(value);
}
export function validEvidence(mode:string,name:string,reference:string,file:{name:string;size:number}|undefined,maximum:number,optional:boolean):boolean {
 if(mode==='none')return optional;
 if(mode==='physical')return validText(name,160)&&validText(reference,250);
 return mode==='digital'&&!!file&&file.size>0&&file.size<=maximum&&/\.(pdf|png|jpe?g)$/i.test(file.name);
}
