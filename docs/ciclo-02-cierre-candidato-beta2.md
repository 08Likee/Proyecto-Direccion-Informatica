# Ciclo 2 — Registro de cierre técnico y aceptación pendiente de Beta 2

Fecha local de las evidencias: 03/12/2026 (Bolivia, UTC−04:00). Candidata a `v0.1.0-beta.2`; no constituye liberación ni aceptación institucional. Base: A01–A10, incluida corrección SQL A09 (036) y corrección del verificador A10. El operador conserva la base original y el repositorio remoto sin cambios en esta entrega documental. No se modifica versión de paquetes ni se crea etiqueta.

## Evidencias reales recibidas

| Comprobación | Resultado observado | Estado |
|---|---|---|
| A10 corregido, `npm test` | 328 pruebas, 328 superadas, 0 fallos, 0 omitidas | Superado |
| A10, `npm run typecheck`, `npm run build` | TypeScript y compilación de ambos proyectos correctos | Superado |
| A10, `npm run test:import-extraction` | 5/5 | Superado |
| A10 corregido, `npm run test:bundle` | BUNDLE C2 A10 OK; entrada 248690 bytes, mayor chunk 248690 bytes, 19 chunks JS, 17 módulos diferidos; límite 500000 bytes | Superado |
| A10, `npm run beta:stabilize` | ESTABILIZACION C2 A10 OK; 9 sesiones creadas y cerradas, 27 denegaciones, 3 originales privados y 3 tareas de importación | Superado |
| A10 corregido, `npm run beta:regression` | REGRESION OK; 6/6 sesiones, 4 preferencias restauradas, ambos catálogos, 14 detalles públicos B24, 10 metadatos de adjuntos y 1 original de imagen | Superado |
| A10 corregido, `npm run beta:quality` | CALIDAD API B30 OK; 570 muestras de carga, 0 errores, 0 errores de cierre | Superado |
| Inventario antes/después de A10 | 145/145 referencias verificadas; 0 faltantes, inconsistentes, metadatos inválidos, externas o entradas no reconocidas; 2 sin referencia conservadas; inventario completo y de solo lectura | Superado con excepción documentada |
| Migraciones | Hasta 036 aplicada; A10 y corrección sin migraciones | Superado en alcance de aceptación |

Evidencias generadas en el directorio protegido de aceptación: `estabilizacion-c2a10-42d425dd-9039-4c88-8931-40b26b06ff35.json` y `calidad-beta30-ef65b7cd-dfad-4eaa-8995-45bb3e0391d7.json`. Conservar allí; no publicar datos, contraseñas, tokens, archivos privados, rutas sensibles o identificadores personales. Los resultados anteriores proceden de las consolas compartidas por el operador, no de una ejecución directa de PostgreSQL por el asistente. La línea de éxito que aparece dentro de la suite unitaria corresponde a la simulación; la evidencia de integración es la ejecución independiente A10.

### Rendimiento B30 (API local, no extremo a extremo)

| Escenario | Operación | Muestras | Errores | P95 ms | Máx. ms |
|---|---|---:|---:|---:|---:|
| 4 internos / 0 visitantes | Perfil | 16 | 0 | 125,56 | 125,56 |
| 4 / 0 | Catálogo trámite | 2 | 0 | 18,72 | 18,72 |
| 4 / 0 | Catálogo especial | 2 | 0 | 22,97 | 22,97 |
| 10 internos / 100 visitantes | Perfil | 42 | 0 | 187,73 | 203,28 |
| 10 / 100 | Publicaciones listado | 250 | 0 | 246,42 | 273,18 |
| 10 / 100 | Publicación detalle | 250 | 0 | 244,79 | 262,87 |
| 10 / 100 | Catálogo trámite | 4 | 0 | 145,82 | 145,82 |
| 10 / 100 | Catálogo especial | 4 | 0 | 159,83 | 159,83 |

Todas las operaciones medidas cumplen la referencia API de 2000 ms. Las muestras de dos o cuatro peticiones son escasas; no extrapolar a producción, tráfico continuo, IA, transferencia de archivos ni a todos los módulos C2. JS inicial de A09 590,17 kB a A10 248,69 kB (−57,86%); gzip 167,91 a 78,06 kB. Medida de código compilado, no tiempo real de carga de página.

## Puerta de aceptación de interfaz

1. Con backend y frontend detenidos, 5173 libre y sin iniciar servicios reales para las pruebas simuladas, ejecutar desde raíz `npm run test:e2e -- tests/e2e/lazy-modules-c2a10.spec.ts` (4 ejecuciones previstas: 2 casos × 2 proyectos). Si pasa, ejecutar `npm run test:e2e` (44 ejecuciones enumeradas mediante `playwright test --list`, incluye las cuatro anteriores). Si Playwright informa que Chromium no está instalado, no confundirlo con un fallo funcional; instalar únicamente con autorización del operador mediante `npx playwright install chromium`, o registrar bloqueo. No correr las suites contra una base real: las pruebas usan respuestas simuladas y no todas interceptan todas las rutas. No activar canales externos. Registrar salida real, incluyendo omitidos, reintentos y fallos. No repetir integración A10, migraciones ni altas anteriores por este paso.
2. Finalizadas las pruebas simuladas, iniciar backend de aceptación con `npm run beta:start` en una terminal; usar los roles y credenciales habituales de 5433. No iniciar el servidor PostgreSQL por segunda vez si está activo. Para esta revisión de solo lectura, mantener `DI_BETA_IMPORTACION_LOCAL=0`, `DI_BETA_ASISTENTE_DOCUMENTAL_LOCAL=0`, `DI_BETA_IA_GENERAL_LOCAL=0` (variables en la terminal del backend, antes de iniciar); correo/push externos desactivados por lanzador. En segunda terminal `npm run dev:frontend`; abrir `http://127.0.0.1:5173/`. Usar únicamente datos ficticios ya existentes y permisos efectivos; no cambiar asignaciones, no cargar originales nuevos ni modificar registros de negocio. Sesiones y auditoría se generan normalmente. Cerrar sesión al acabar; Ctrl+C en las dos terminales detiene frontend/backend, no el clúster.
3. Registrar cada fila del recorrido siguiente como SUPERADO / FALLIDO / BLOQUEADO / PENDIENTE, navegador y versión, ancho, cuenta de prueba por alias (sin correo), resultado y evidencia anonimizada. Todos los estados arrancan PENDIENTE. Si falta una capacidad o permiso, no sustituirlo por un resultado inventado.

| Caso | Recorrido de lectura y navegación | Resultado esperado | Estado inicial |
|---|---|---|---|
| UI-01 | Visitante: portal, publicación vigente, detalle, original público, retorno | Sin sesión, sin datos privados, enlace correcto | PENDIENTE |
| UI-02 | Acceso y salida: Director de aceptación y cuenta ficticia de menor permiso | Menú acorde a permisos; sin acceso ajeno; salida retira contenido privado | PENDIENTE |
| UI-03 | CU-10 POA: plan y actividad ficticios, historial, fuente | Fechas, seguimiento y presupuesto solo con permiso; originales contextualizados | PENDIENTE |
| UI-04 | CU-11–13: solicitudes docentes, perfil y CV existentes | Consulta, decisiones e invitaciones históricas; no alta ni modificación | PENDIENTE |
| UI-05 | CU-14–15: evento, solicitud y reserva existentes | Planificación/realización distinguibles; disponibilidad conocida y decisión coherente | PENDIENTE |
| UI-06 | CU-16–17: antecedentes de titulación e investigación | Modalidades, fechas, autores, documentos e historial según alcance implementado | PENDIENTE |
| UI-07 | CU-24: búsqueda de datos ficticios; filtro de ámbito, fechas y apertura de fuente | Coincidencias convencionales; no afirmar semántica; permiso contextual | PENDIENTE |
| UI-08 | CU-30: abrir tareas existentes de importación desde la interfaz | Fuente, estado, unidades y resultados; sin nueva carga ni confirmación | PENDIENTE |
| UI-09 | CU-31: abrir conversación ficticia 37 del titular y sus originales | Historial y cálculos previos; sin modelo externo ni documento nuevo | PENDIENTE |
| UI-10 | Teclado, foco visible, etiquetas, errores, temas, español/inglés y anchuras 360/768/1280 px | Sin controles inaccesibles ni desbordamiento que impida uso; registrar deficiencias | PENDIENTE |
| UI-11 | Voz local: dictar frase ficticia, revisar, editar, cancelar/cambiar idioma; reproducir respuesta autorizada | No envío automático ni proveedor remoto; si no hay voz local, chat escrito usable y voz BLOQUEADA | PENDIENTE |

Para UI-11 no instalar automáticamente paquetes de idioma. La captura real puede necesitar permiso de micrófono, navegador compatible e idioma local instalado; no habilitar fallback remoto. No enviar un turno adicional si solo se comprueba edición/cancelación. La reproducción de una respuesta existente revalida autorización. Preferir las pruebas de contraste y reflujo manual además de axe: la suite inicial no cubre todos los criterios WCAG 2.2 A/AA ni todos los navegadores. Si el operador no dispone de navegador adicional o medio de respaldo independiente, registrar limitación, no declarar conformidad.

## Cierre y decisiones pendientes

- Los diez incrementos de C2 están entregados y sus integraciones API superadas en el alcance implementado. Esto no significa que los 34 CU o todos sus requisitos estén completos. CU-24/RF-19: búsqueda convencional, semántica e indexación de contenido pendientes. CU-30/RF-29: piloto investigación; otros destinos, OCR, aislamiento y antimalware pendientes. CU-31/RF-23/RF-25: conversación y cálculos deterministas parciales; modelo real, recomendaciones, resúmenes, documentos múltiples y voz real pendientes. RF-17 y RF-18 requieren definición institucional. Se mantienen los pendientes RNF/RIU de `docs/ciclo-02-avance-10.md` salvo las mediciones concretas de bundle y B30 ya obtenidas.
- Conservar dos huérfanos, sin atribuir origen demostrado ni purgar/reasociar. Respaldo independiente y restauración (RNF-12) pendientes; conservar copia conjunta de base y archivos cuando se disponga de medio autorizado. HTTPS, producción, antimalware y evaluación de IA no se consideran certificados.
- Aviso MODULE_TYPELESS_PACKAGE_JSON no bloquea las pruebas ejecutadas. No cambiar `type` del backend automáticamente: puede alterar compatibilidad con la salida CommonJS. No modificar dependencias como parte del cierre documental.
- Tras navegador/recorrido manual: revisar fallos y bloqueos, registrar decisión explícita sobre alcance parcial, revisar `git status --short` y `git diff --check` antes de preparar versión. No usar `git add -A` indiscriminadamente (secretos/archivos privados), ni crear etiqueta, commit o push automáticamente. La versión de paquetes permanece `0.1.0-alpha.1` en este punto.

## Siguiente ciclo (plan, no implementación)

Cap. 5, `GRUPO #6 - FINAL TG1.docx`, casos asignados al Ciclo 3: CU-18 Elaborar y consultar planificación académica; CU-19 Gestionar oferta académica, grupos, cupos e históricos; CU-20 Estimar demanda y evaluar déficits de cupos; CU-21 Gestionar planes curriculares y equivalencias; CU-22 Registrar migraciones curriculares; CU-23 Analizar convalidaciones y documentar resultados de migración; CU-25 Generar y exportar reportes; CU-26 Consultar indicadores y estadísticas. Dependencias propuestas: planificación antes de oferta; oferta/históricos antes de estimación; planes/equivalencias antes de migraciones/convalidaciones; reportes e indicadores sobre datos validados. Releer procesos, reglas, criterios y diseño físico en cada incremento. No inventar reglas de cálculo, equivalencias o parámetros institucionales. No ejecutar migraciones nuevas en este cierre.

### Incidencia de aceptación Playwright — 3 de diciembre de 2026

- Chromium instalado; las cuatro ejecuciones A10 pasaron (7,6 s). Suite completa: 34/44, diez fallos en cinco escenarios duplicados escritorio/móvil. No se declara aceptación total.
- Se explicitan los nombres accesibles bilingües de los selectores de preferencias, cuentas y auditoría. Se comprueba la estructura de listas de auditoría antes de renderizarla; no se presume acceso a módulos si faltan metadatos.
- La simulación de auditoría incluye `modulos`; la de cuentas incluye el estado y protección de roles. Se espera que el área privada esté montada antes de abrir el menú móvil. La prueba de paquetes mantiene la comprobación de ausencia de consultas anticipadas y verifica que un Director con permiso de consulta no pueda abrir roles ni crear cuentas.
- El fixture compartido intercepta API en todo el contexto, incluidas nuevas pestañas, desactiva service workers y solo permite respuestas predeterminadas para dos consultas GET pasivas. Cualquier otra petición no simulada recibe 503 y hace fallar la prueba. No usa el backend ni las credenciales reales.
- Repetir `npm test`, `npm run typecheck`, `npm run build`, `npm run test:bundle`, `npm run test:e2e -- tests/e2e/acceso.spec.ts tests/e2e/temas.spec.ts` (20 ejecuciones) y `npm run test:e2e` (44 ejecuciones). Las pruebas e2e de esta corrección quedan pendientes en Windows; no se modifica la política de permisos ni la base de datos.
