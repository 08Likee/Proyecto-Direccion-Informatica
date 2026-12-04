// Preliminary UX checks mirror the existing contract; the server remains authoritative.
export type FacultyData={naturaleza:string;tipo:string;nombre:string|null;cobertura:string|null;fecha:string;modalidad:string|null;periodo:string|null;profesional:string|null};
export type FacultyIssue='type'|'date'|'period'|'mode'|'coverage'|'identity'|'name'|'identifiers';
export const validText=(value:string,max:number)=>!!value.trim()&&[...value.trim()].length<=max&&!/[\p{Cc}\p{Cf}]/u.test(value);
const validId=(v:string)=>/^[1-9]\d{0,18}$/.test(v)&&BigInt(v)<=9223372036854775807n;
const validDate=(v:string)=>/^\d{4}-\d{2}-\d{2}$/.test(v)&&!v.startsWith('0000')&&Number.isFinite(Date.parse(v+'T00:00:00Z'))&&new Date(v+'T00:00:00Z').toISOString().slice(0,10)===v;
export function facultyIssues(d:FacultyData,nueva:boolean,registration:string,ci:string,today:string,periods:readonly string[]):FacultyIssue[]{
 const issues:FacultyIssue[]=[];const individual=d.naturaleza==='SOLICITUD_INDIVIDUAL';
 if(!['SOLICITUD_INDIVIDUAL','COBERTURA'].includes(d.naturaleza)||!(individual?['INTERINATO','SUPLENCIA','ANIO_SABATICO']:['INTERINATO','SUPLENCIA']).includes(d.tipo))issues.push('type');
 if(!validDate(d.fecha)||d.fecha>today)issues.push('date');
 if((individual&&!d.periodo)||(d.periodo!==null&&(!validId(d.periodo)||!periods.includes(d.periodo))))issues.push('period');
 if(d.modalidad!==null&&!(individual?['PRESENCIAL','VIRTUAL']:['PRESENCIAL','VIRTUAL','AMBAS']).includes(d.modalidad))issues.push('mode');
 if((!individual&&!d.cobertura)||(d.cobertura!==null&&!validText(d.cobertura,500)))issues.push('coverage');
 if((individual&&!d.profesional&&!nueva)||(nueva&&d.profesional!==null)||(d.profesional!==null&&!validId(d.profesional))||(!nueva&&((d.nombre!==null)!==(d.profesional!==null))))issues.push('identity');
 if((individual||nueva||d.profesional!==null||d.nombre!==null)&&(!d.nombre||!validText(d.nombre,120)||!/^\p{L}[\p{L}\p{M}]*(?:[ '\u2019-]\p{L}[\p{L}\p{M}]*)*$/u.test(d.nombre.trim())))issues.push('name');
 if(nueva&&[registration,ci].some(v=>v.trim()&&!validText(v,50)))issues.push('identifiers');
 return issues;
}
export function facultyEvidence(mode:string,name:string,reference:string,file:{name:string;size:number}|undefined,max:number){return mode==='physical'?validText(name,160)&&validText(reference,250):mode==='digital'&&!!file&&file.size>0&&file.size<=max&&/\.(pdf|png|jpe?g)$/i.test(file.name);}
