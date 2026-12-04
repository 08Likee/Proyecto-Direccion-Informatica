export type Screen = 'home'|'profile'|'preferences'|'security'|'accounts'|'audit'|'roles'|'correspondence'|'specialCases'|'studentProcedures'|'notifications'|'publications'|'professionalProfiles'|'facultyRequests'|'annualPlan'|'institutionalEvents'|'roomRequests'|'graduationRecords'|'researchRecords'|'institutionalSearch'|'institutionalImport'|'assistantChat'|`PK0${1|2|3|4|5|6|7}`;
export type LiveScreen = 'profile'|'preferences'|'security'|'accounts'|'audit'|'roles'|'correspondence'|'specialCases'|'studentProcedures'|'notifications'|'publications'|'professionalProfiles'|'facultyRequests'|'annualPlan'|'institutionalEvents'|'roomRequests'|'graduationRecords'|'researchRecords'|'institutionalSearch'|'institutionalImport'|'assistantChat';
export type Rights = {roles:readonly string[];permisos:readonly string[]};
export const packages = [
 {id:'PK01',es:'Gestión de Usuarios y Seguridad',en:'Users and Security',image:'circuitos',cases:[['01','Administrar cuentas del personal','Manage staff accounts',1],['02','Administrar roles y permisos','Manage roles and permissions',1],['03','Gestionar cuenta personal y acceso','Manage personal account and access',1],['04','Consultar bitácora de actividades','View activity audit log',1]]},
 {id:'PK02',es:'Gestión Documental y Solicitudes Estudiantiles',en:'Documents and Student Requests',image:'software',cases:[['05','Gestionar correspondencia y documentación','Manage correspondence and documents',1],['06','Registrar y consultar solicitudes de casos especiales','Register and view special cases',1],['07','Resolver solicitudes de casos especiales','Resolve special cases',1],['08','Registrar y consultar trámites estudiantiles','Register and view student procedures',1],['09','Resolver trámites estudiantiles','Resolve student procedures',1]]},
 {id:'PK03',es:'Gestión Administrativa y Docente',en:'Administration and Faculty',image:'ingenieria',cases:[['10','Gestionar el Plan Operativo Anual','Manage annual operating plan',2],['11','Registrar y consultar solicitudes docentes','Register and view faculty requests',2],['12','Resolver solicitudes docentes','Resolve faculty requests',2],['13','Gestionar antecedentes curriculares docentes','Manage faculty academic records',2]]},
 {id:'PK04',es:'Gestión de Actividades y Antecedentes Institucionales',en:'Activities and Institutional Records',image:'redes',cases:[['14','Gestionar eventos institucionales','Manage institutional events',2],['15','Tramitar solicitudes y reservas de ambientes','Process room requests and bookings',2],['16','Gestionar antecedentes de titulación','Manage graduation records',2],['17','Gestionar antecedentes de investigación','Manage research records',2]]},
 {id:'PK05',es:'Gestión y Planificación Académica',en:'Academic Management and Planning',image:'software',cases:[['18','Elaborar y consultar planificación académica','Prepare and view academic planning',3],['19','Gestionar oferta académica, grupos, cupos e históricos','Manage academic offerings and capacity',3],['20','Estimar demanda y evaluar déficits de cupos','Estimate demand and capacity gaps',3],['21','Gestionar planes curriculares y equivalencias','Manage curricula and equivalencies',3],['22','Registrar migraciones curriculares','Register curriculum migrations',3],['23','Analizar convalidaciones y documentar resultados de migración','Analyze credits and document migration results',3]]},
 {id:'PK06',es:'Gestión de Información y Servicios Institucionales',en:'Information and Institutional Services',image:'redes',cases:[['24','Buscar y consultar información institucional','Search institutional information',2],['25','Generar y exportar reportes','Generate and export reports',3],['26','Consultar indicadores y estadísticas','View metrics and statistics',3],['27','Consultar y gestionar notificaciones','Manage notifications',1],['28','Administrar publicaciones institucionales','Manage institutional publications',1],['29','Consultar portal público institucional','View institutional public portal',1],['30','Importar información institucional desde archivos','Import institutional files',2]]},
 {id:'PK07',es:'Asistencia Inteligente',en:'Intelligent Assistance',image:'circuitos',cases:[['31','Consultar y obtener análisis mediante el asistente inteligente','Consult the intelligent assistant',2],['32','Realizar operaciones supervisadas mediante el asistente','Perform supervised operations',4],['33','Gestionar recordatorios y asistencia proactiva','Manage reminders and proactive assistance',4],['34','Realizar aprendizaje interactivo asistido por IA','Use AI-assisted interactive learning',4]]},
] as const;
export const live = [
 {id:'assistantChat',cu:'31',es:'Asistente inteligente',en:'Intelligent assistant',descriptionEs:'Conversaciones privadas y consulta autorizada',descriptionEn:'Private conversations and authorized lookup',icon:'search'},
 {id:'institutionalImport',cu:'30',es:'Importación supervisada',en:'Supervised import',descriptionEs:'Revisar datos de documentos antes de incorporarlos',descriptionEn:'Review document data before importing',icon:'audit'},
 {id:'institutionalSearch',cu:'24',es:'Búsqueda institucional',en:'Institutional search',descriptionEs:'Localizar registros y documentos autorizados',descriptionEn:'Find authorized records and documents',icon:'search'},
 {id:'profile',cu:'03',es:'Mi perfil',en:'My profile',descriptionEs:'Información personal y nombre visible',descriptionEn:'Personal information and display name',icon:'user'},
 {id:'preferences',cu:'03',es:'Preferencias personales',en:'Personal preferences',descriptionEs:'Idioma y apariencia',descriptionEn:'Language and appearance',icon:'settings'},
 {id:'security',cu:'03',es:'Seguridad de la cuenta',en:'Account security',descriptionEs:'Cambiar contraseña',descriptionEn:'Change password',icon:'lock'},
 {id:'accounts',cu:'01',es:'Cuentas del personal',en:'Staff accounts',descriptionEs:'Consultar y administrar cuentas',descriptionEn:'Search and manage staff accounts',icon:'users'},
 {id:'roles',cu:'02',es:'Roles y permisos',en:'Roles and permissions',descriptionEs:'Consultar y configurar roles',descriptionEn:'View and configure roles',icon:'lock'},
 {id:'correspondence',cu:'05',es:'Correspondencia',en:'Correspondence',descriptionEs:'Registro y seguimiento de comunicaciones',descriptionEn:'Record and track communications',icon:'audit'},
 {id:'specialCases',cu:'06',es:'Casos especiales',en:'Special cases',descriptionEs:'Registro, consulta y resolución',descriptionEn:'Registration, review and decision',icon:'audit'},
 {id:'studentProcedures',cu:'08',es:'Trámites estudiantiles',en:'Student procedures',descriptionEs:'Registro, consulta y resolución',descriptionEn:'Registration, review and decision',icon:'audit'},
 {id:'institutionalEvents',cu:'14',es:'Eventos institucionales',en:'Institutional events',descriptionEs:'Eventos, realización y evidencias',descriptionEn:'Events, completion and evidence',icon:'audit'},
 {id:'roomRequests',cu:'15',es:'Solicitudes y reservas de ambientes',en:'Room requests and bookings',descriptionEs:'Ocupación registrada y decisiones',descriptionEn:'Recorded occupancy and decisions',icon:'audit'},
 {id:'graduationRecords',cu:'16',es:'Antecedentes de titulación',en:'Graduation records',descriptionEs:'Titulados históricos y estado básico',descriptionEn:'Historical graduates and basic status',icon:'audit'},
 {id:'researchRecords',cu:'17',es:'Antecedentes de investigación',en:'Research records',descriptionEs:'Trabajos, autorías y respaldos',descriptionEn:'Research, authors and evidence',icon:'audit'},
 {id:'annualPlan',cu:'10',es:'Plan Operativo Anual',en:'Annual operating plan',descriptionEs:'Actividades, cronograma y seguimiento',descriptionEn:'Activities, schedule and follow-up',icon:'audit'},
 {id:'facultyRequests',cu:'11',es:'Solicitudes docentes',en:'Faculty requests',descriptionEs:'Solicitudes, decisiones y cobertura docente',descriptionEn:'Requests, decisions and faculty coverage',icon:'audit'},
 {id:'professionalProfiles',cu:'13',es:'Antecedentes curriculares docentes',en:'Faculty curriculum records',descriptionEs:'Perfiles profesionales, CV y respaldos',descriptionEn:'Professional profiles, CVs and evidence',icon:'users'},
 {id:'notifications',cu:'27',es:'Notificaciones',en:'Notifications',descriptionEs:'Avisos internos propios',descriptionEn:'Your internal notices',icon:'audit'},
 {id:'publications',cu:'28',es:'Publicaciones institucionales',en:'Institutional publications',descriptionEs:'Borradores y difusión pública',descriptionEn:'Drafts and public releases',icon:'audit'},
 {id:'audit',cu:'04',es:'Bitácora de actividades',en:'Activity audit log',descriptionEs:'Consultar eventos autorizados',descriptionEn:'Read authorized events',icon:'audit'},
] as const;
export function canOpen(screen:Screen, rights:Rights):boolean {
 if(screen==='home'||screen==='profile'||screen==='preferences'||screen==='security')return true;
 if(screen==='accounts')return rights.roles.includes('DIRECTOR')&&rights.permisos.includes('CU01_CONSULTAR_CUENTAS_BETA');
 if(screen==='roles')return rights.roles.includes('DIRECTOR')&&rights.permisos.includes('CU02_ADMINISTRAR_ROLES_BETA');
 if(screen==='correspondence')return rights.permisos.includes('CU05_CONSULTAR_CORRESPONDENCIA_BETA');
 if(screen==='specialCases')return rights.permisos.includes('SOL_CASOS_CONSULTAR_BETA');
 if(screen==='studentProcedures')return rights.permisos.includes('SOL_TRAMITES_CONSULTAR_BETA');
 if(screen==='institutionalEvents')return rights.permisos.includes('CU14_CONSULTAR_EVENTOS_BETA');
 if(screen==='roomRequests')return rights.permisos.includes('CU15_CONSULTAR_AMBIENTES_BETA');
 if(screen==='graduationRecords')return rights.permisos.includes('CU16_CONSULTAR_TITULACION_BETA');
 if(screen==='researchRecords')return rights.permisos.includes('CU17_CONSULTAR_INVESTIGACION_BETA');
 if(screen==='annualPlan')return rights.permisos.includes('CU10_CONSULTAR_POA_BETA');
 if(screen==='facultyRequests')return rights.permisos.includes('CU11_CONSULTAR_DOCENTES_BETA');
 if(screen==='professionalProfiles')return rights.permisos.includes('CU13_CONSULTAR_PERFILES_BETA');
 if(screen==='assistantChat')return rights.permisos.includes('CU31_USAR_ASISTENTE_BETA');
 if(screen==='institutionalImport')return ['CU30_IMPORTAR_INFORMACION_BETA','CU17_CONSULTAR_INVESTIGACION_BETA','CU17_GESTIONAR_INVESTIGACION_BETA','CU17_DOCUMENTOS_INVESTIGACION_BETA'].every(p=>rights.permisos.includes(p));
 if(screen==='institutionalSearch')return rights.permisos.includes('CU24_BUSCAR_INFORMACION_BETA');
 if(screen==='notifications')return rights.permisos.includes('AVISOS_PROPIOS_BETA');
 if(screen==='publications')return rights.permisos.includes('PUBLICACIONES_CONSULTAR_BETA');
 if(screen==='audit')return ['M01','M02','M04','M05'].some(m=>rights.permisos.includes('CU04_CONSULTAR_AUDITORIA_'+m+'_BETA'));
 // El mapa de paquetes es informativo para toda cuenta autenticada; no autoriza operaciones.
 return packages.some(p=>p.id===screen);
}
export function visibleScreens(rights:Rights){return live.filter(x=>canOpen(x.id,rights));}

// Los casos de uso se mantienen para trazabilidad, pero la interfaz presenta procesos de trabajo.
export function packageSections(id:string){
 const p=packages.find(x=>x.id===id);if(!p)return [];
 const merged:Record<string,{ids:string[];es:string;en:string}[]>={PK02:[{ids:['06','07'],es:'Solicitudes de casos especiales',en:'Special case requests'},{ids:['08','09'],es:'Trámites estudiantiles',en:'Student procedures'}],PK03:[{ids:['11','12'],es:'Solicitudes docentes',en:'Faculty requests'}]};
 const groups=merged[id]??[];
 return p.cases.flatMap(c=>{const g=groups.find(g=>g.ids.includes(c[0]));if(g)return g.ids[0]===c[0]?[{ids:g.ids,es:g.es,en:g.en}]:[];return [{ids:[c[0]],es:c[1],en:c[2]}];});
}

// R04: navegación local; el catálogo no sustituye la autorización del servidor.
export const RECENT_LIMIT=10;
export function recentKey(account:string):string|null {
 return /^[1-9][0-9]{0,18}$/.test(account)?`di-recent-functions-v1:${account}`:null;
}
export function recentScreens(value:unknown,rights:Rights):LiveScreen[] {
 if(!Array.isArray(value))return [];
 const allowed=new Set<unknown>(visibleScreens(rights).filter(x=>x.cu!=='03').map(x=>x.id));
 return [...new Set(value.filter((x):x is LiveScreen=>allowed.has(x)))].slice(0,RECENT_LIMIT);
}
export function recordRecent(value:unknown,screen:Screen,rights:Rights):LiveScreen[] {
 return recentScreens([screen,...(Array.isArray(value)?value:[])],rights);
}
export function packageNavigation(rights:Rights){
 const allowed=visibleScreens(rights);
 return packages.map(p=>({ ...p, functions:allowed.filter(x=>p.cases.some(c=>c[0]===x.cu)), restricted:live.filter(x=>p.cases.some(c=>c[0]===x.cu)&&!canOpen(x.id,rights)), pending:p.cases.filter(c=>c[3]>2), mapAllowed:canOpen(p.id,rights)}));
}
const searchAliases:Partial<Record<LiveScreen,readonly string[]>>={professionalProfiles:['perfiles profesionales','currículum','CV','professional profiles','resume'],graduationRecords:['titulados','estudiantes','graduates'],roomRequests:['ambientes','reservas','rooms','bookings'],audit:['auditoría','audit'],assistantChat:['chat','IA','AI']};
const normalized=(s:string)=>s.normalize('NFD').replace(/[\u0300-\u036f]/g,'').toLowerCase().trim().replace(/\s+/g,' ');
export function searchFunctions(query:string,idioma:'es'|'en',rights:Rights){
 const q=normalized(query.slice(0,120));if(!q)return [];
 return visibleScreens(rights).map(item=>{
  const labels=[item[idioma],...(searchAliases[item.id]??[])].map(normalized);
  const rank=labels[0].startsWith(q)?0:labels.some(s=>s.startsWith(q))?1:labels.some(s=>s.split(' ').some(w=>w.startsWith(q)))?2:labels.some(s=>s.includes(q))?3:4;
  return {item,rank};
 }).filter(x=>x.rank<4).sort((a,b)=>a.rank-b.rank||a.item[idioma].localeCompare(b.item[idioma],idioma)).slice(0,10).map(x=>x.item);
}

export function caseAvailability(cu:string,rights:Rights):'available'|'restricted'|'planned'{
 const decision:Record<string,{screen:LiveScreen;permission:string}>={ '07':{screen:'specialCases',permission:'SOL_CASOS_RESOLVER_BETA'},'09':{screen:'studentProcedures',permission:'SOL_TRAMITES_RESOLVER_BETA'},'12':{screen:'facultyRequests',permission:'CU12_RESOLVER_DOCENTES_BETA'} };
 if(cu==='29')return 'available';
 const d=decision[cu];if(d)return canOpen(d.screen,rights)&&rights.roles.includes('DIRECTOR')&&rights.permisos.includes(d.permission)?'available':'restricted';
 const screens=live.filter(x=>x.cu===cu);return screens.length?screens.some(x=>canOpen(x.id,rights))?'available':'restricted':'planned';
}
