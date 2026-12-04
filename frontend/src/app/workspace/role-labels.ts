export const ASSISTANT_ROLE='CFG_ASISTENTE_BETA';
const predefined:Record<string,[string,string]>={DIRECTOR:['Director de Carrera','Department director'],COORDINADOR:['Coordinador/a','Coordinator'],PERSONAL_APOYO:['Personal de apoyo','Support staff'],[ASSISTANT_ROLE]:['Acceso al asistente inteligente','Intelligent assistant access']};
export function roleLabel(code:string,idioma:'es'|'en',names?:Readonly<Record<string,string>>):string {
 const fixed=Object.hasOwn(predefined,code)?predefined[code]:undefined;
 if(fixed)return fixed[idioma==='es'?0:1];
 const label=names&&Object.hasOwn(names,code)?names[code]:undefined;
 return typeof label==='string'&&label.trim()&&label!==code?label:(idioma==='es'?'Rol personalizado':'Custom role');
}
export function roleLabels(codes:readonly string[],idioma:'es'|'en',names?:Readonly<Record<string,string>>){return codes.map(c=>roleLabel(c,idioma,names)).join(' · ');}
