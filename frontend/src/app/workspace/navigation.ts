export type Screen = 'home'|'profile'|'preferences'|'security'|'accounts'|'audit'|'roles'|'correspondence'|'specialCases'|'studentProcedures'|'notifications'|'publications'|`PK0${1|2|3|4|5|6|7}`;
export type LiveScreen = 'profile'|'preferences'|'security'|'accounts'|'audit'|'roles'|'correspondence'|'specialCases'|'studentProcedures'|'notifications'|'publications';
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
 {id:'profile',cu:'03',es:'Mi perfil',en:'My profile',descriptionEs:'Información personal y nombre visible',descriptionEn:'Personal information and display name',icon:'user'},
 {id:'preferences',cu:'03',es:'Preferencias personales',en:'Personal preferences',descriptionEs:'Idioma y apariencia',descriptionEn:'Language and appearance',icon:'settings'},
 {id:'security',cu:'03',es:'Seguridad de la cuenta',en:'Account security',descriptionEs:'Cambiar contraseña',descriptionEn:'Change password',icon:'lock'},
 {id:'accounts',cu:'01',es:'Cuentas del personal',en:'Staff accounts',descriptionEs:'Consultar y administrar cuentas',descriptionEn:'Search and manage staff accounts',icon:'users'},
 {id:'roles',cu:'02',es:'Roles y permisos',en:'Roles and permissions',descriptionEs:'Consultar y configurar roles',descriptionEn:'View and configure roles',icon:'lock'},
 {id:'correspondence',cu:'05',es:'Correspondencia',en:'Correspondence',descriptionEs:'Registro y seguimiento de comunicaciones',descriptionEn:'Record and track communications',icon:'audit'},
 {id:'specialCases',cu:'06',es:'Casos especiales',en:'Special cases',descriptionEs:'Registro, consulta y resolución',descriptionEn:'Registration, review and decision',icon:'audit'},
 {id:'studentProcedures',cu:'08',es:'Trámites estudiantiles',en:'Student procedures',descriptionEs:'Registro, consulta y resolución',descriptionEn:'Registration, review and decision',icon:'audit'},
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
 if(screen==='notifications')return rights.permisos.includes('AVISOS_PROPIOS_BETA');
 if(screen==='publications')return rights.permisos.includes('PUBLICACIONES_CONSULTAR_BETA');
 if(screen==='audit')return ['M01','M02','M04'].some(m=>rights.permisos.includes('CU04_CONSULTAR_AUDITORIA_'+m+'_BETA'));
 // El catálogo futuro es informativo y visible solo al Director; no equivale a permisos operativos.
 return rights.roles.includes('DIRECTOR')&&packages.some(p=>p.id===screen);
}
export function visibleScreens(rights:Rights){return live.filter(x=>canOpen(x.id,rights));}

// Los casos de uso se mantienen para trazabilidad, pero la interfaz presenta procesos de trabajo.
export function packageSections(id:string){
 const p=packages.find(x=>x.id===id);if(!p)return [];
 const merged:Record<string,{ids:string[];es:string;en:string}[]>={PK02:[{ids:['06','07'],es:'Solicitudes de casos especiales',en:'Special case requests'},{ids:['08','09'],es:'Trámites estudiantiles',en:'Student procedures'}],PK03:[{ids:['11','12'],es:'Solicitudes docentes',en:'Faculty requests'}]};
 const groups=merged[id]??[];
 return p.cases.flatMap(c=>{const g=groups.find(g=>g.ids.includes(c[0]));if(g)return g.ids[0]===c[0]?[{ids:g.ids,es:g.es,en:g.en}]:[];return [{ids:[c[0]],es:c[1],en:c[2]}];});
}
