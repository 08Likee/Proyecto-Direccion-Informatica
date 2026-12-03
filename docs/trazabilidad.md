# Matriz de trazabilidad — ciclo 1, avance 01

Fuente: Grupo#6 - Taller.docx, capítulo 5, tablas 81–89 y 107–109. CU-29: RF-27, RF-28; RN-02, RN-10; RNF-02, RNF-06, RNF-09, RNF-10, RNF-11; RIU-07, RIU-08, RIU-10, RIU-11, RIU-12, RIU-13.

| CU | Estado |
|---|---|
| CU-01 | Pendiente |
| CU-02 | Pendiente |
| CU-03 | Pendiente |
| CU-04 | Pendiente |
| CU-05 | Pendiente |
| CU-06 | Pendiente |
| CU-07 | Pendiente |
| CU-08 | Pendiente |
| CU-09 | Pendiente |
| CU-27 | Pendiente |
| CU-28 | Pendiente |
| CU-29 | Parcial: portal, filtro por categoría, detalle textual, preferencias, estados de error y vacío. Descarga, rutas directas en frontend, contratos institucionales y verificación contra DB real pendientes. |

CU-29 proceso 1: App.tsx, Publicaciones.tsx y API de listado; proceso 2: API de consulta por versión, vista vigente; archivos no habilitados, sin inferencias privadas; proceso 3: preferences.ts + texts.ts. Pruebas unitarias de identificadores, filtros y preferencias; pruebas navegador simuladas definidas, no ejecutadas. Falta comprobar con PostgreSQL real vigencia, retiros, sustitución, roles y campos aprobados. Categorías de filtro técnicas propuestas, excepto LISTADO_RESULTADOS que figura en SQL; validar catálogo antes de aceptación. No hay aceptación institucional ni cobertura integral.

## Avance 02
CU-03, procesos 1, 2, 5, 6 (solo nombre visible) y 7: implementación parcial de acceso, cierre, lectura de perfil y roles/permisos, edición de nombre y preferencias. `AccessController`, `AccessService`, `AccessRepository`, `access.model.ts`, `Access.tsx`. Pruebas unitarias de hash, token, validaciones, limitación y catálogos. HTTP real y navegador simulados preparados; falta evidencia de ejecución. Procesos 3, 4, 8 y fotografía pendientes. CU-04: solo registro de eventos de acceso; consulta de bitácora pendiente. CU-29: mejora visual de fondo, sin cambiar cobertura funcional previa. Resto sin cambios; ningún CU cerrado.

## Avance 21 — revisión de pre-cierre (sin aceptación)

Base: capítulo 5, tablas 81–89 y 107–109 de Grupo#6 - Taller; RF-01–08, RF-22, RF-27, RF-28 y RNF asociados. Las evidencias siguientes son rutas de implementación, no resultados de aceptación. El equipo confirmó migraciones 001–020, 110 pruebas unitarias, typecheck y build antes del avance 21. No se presume que las integraciones hayan sido ejecutadas.

| CU | Evidencia de implementación al pre-cierre | Brecha / evidencia por obtener |
|---|---|---|
| CU-01 | AccessService, AccountAdministration, StaffEditor: altas, invitación, estado, rectificaciones | Activación y correo real, unicidad concurrente y revocación en PostgreSQL; probar rectificación combinada si procede |
| CU-02 | RolesPanel, TransferPanel, migraciones 006, 007, 014, 020 | Transferencia ordinaria y extraordinaria en copia aislada; roles residuales, avisos y concurrencia |
| CU-03 | Access, InvitationPanel, ProfilePhoto: sesión, recuperación, perfil y preferencias | Recepción real de enlaces, políticas de sesión, navegación por teclado y verificación de imágenes |
| CU-04 | AuditPanel, audit.model, migración 017: consulta por ámbito y detalle | Verificar permisos independientes, eventos de fallo y cobertura de operaciones sensibles; no se concede permiso al recurso por consultar auditoría |
| CU-05 | Correspondence, ArchivosService: alta, consulta, seguimiento, rectificación y reutilización | Adjuntar en alta de correspondencia de forma atómica, revisión de coincidencias, disponibilidad y permisos de archivo; pruebas de actuaciones |
| CU-06 | StudentRequests, SolicitudesService: alta física/digital, consulta y corrección | Duplicados bloqueados: falta flujo de revisión de coincidencias justificadas; verificar respaldos y aviso |
| CU-07 | SolicitudesService.resolve: decisión expresa del Director con respaldo | Pruebas de simultaneidad y acceso; PPA solo antecedente oficial, sin automatización; IA corresponde a ciclo posterior |
| CU-08 | StudentRequests: cuatro tipos de trámite, filtros y corrección pendiente | Revisar coincidencias y requisitos documentales conocidos, no inferir requisitos sin fuente oficial |
| CU-09 | SolicitudesService.resolve: decisión y fundamento, aviso | Comprobación de requisitos aplicables y versión documentada pendiente de definición/fuente; no declarar elegibilidad automática |
| CU-27 | NoticesPanel, worker y adaptadores: avisos, correo y push | Configuración autorizada, recepción real, consentimiento, reintentos y revocación; canales externos desactivados por defecto |
| CU-28 | PublicationPanel, versiones, adjuntos, selección de resultados y corrección | Aprobar campos publicables y cierre de evaluación; validar sustitución y retiro en PostgreSQL. Difusión de identificadores desactivada por defecto |
| CU-29 | Publicaciones, preferencias, API pública; avance 21: enlaces directos a versión y consulta consistente | Verificar navegador, enlaces de versiones retiradas, descargas, temas, idiomas, accesibilidad y carga mixta |

Avance 21: límite global provisional de dos solicitudes POST binarias simultáneas antes del parser (no es autenticación, no sustituye los permisos del servicio); 50.000.000 bytes por documento; rechazo temprano de cabeceras inválidas. El almacenamiento sigue en memoria y las descargas no quedan acotadas por este límite. Pendientes: streaming, análisis antimalware, reconciliación de archivos huérfanos, política de retención/respaldos, HTTPS y prueba RNF-07 de concurrencia. El enlace de portal usa `#publicaciones/<id_version>`; no expone identificadores privados ni recupera contenido desde caché local. La consulta SQL de detalle y adjuntos usa una sola instantánea. No hay nueva migración ni alteración del SQL original.

## Avance 22 — cierre parcial de brechas documentales
CU-05: alta de correspondencia con original digital opcional, permisos de registro y archivo, misma transacción de PostgreSQL para metadatos/vínculo/auditoría. Sin borrar el original ante fallo; el archivo físico en disco puede quedar huérfano si falla la transacción (reconciliación pendiente). La selección de un original existente en el mismo alta queda pendiente; se mantiene reutilización desde la ficha. CU-06 y CU-08: coincidencia por registro estudiantil, tipo y periodo, comparación de hasta 20 antecedentes (fecha, modalidad, estado e ID) y motivo explícito si se justifica conservar un antecedente distinto; revalida dentro de la transacción, registra la revisión en auditoría. No constituye prueba automática de que sean documentos distintos; el responsable verifica la fuente. CU-09: aceptar exige referencia textual de disposición/versión oficial revisada manualmente y respaldo exacto, conserva referencia en fundamento y auditoría; no existe catálogo de requisitos aprobado ni evaluación automática. No se ha verificado la autenticidad de la disposición. Pruebas funcionales y PostgreSQL pendientes de ejecución local. Sin nueva migración, sin cambios del SQL original ni dependencias. Se conserva 50 MB y se limita metadata de alta digital codificada a 6000 caracteres, como en el contrato previo; si supera ese límite, la operación se rechaza y debe ajustarse sin omitir datos obligatorios. No es aceptación del ciclo.

## Avance 23 — preparación de aceptación y almacenamiento
Control provisional de dos descargas binarias activas por proceso, independiente de las dos cargas de 50 MB; incluye adjuntos públicos, privados y fotografías. El almacenamiento valida identidad del archivo abierto, enlaces físicos, permisos POSIX y tamaño/hash; Windows requiere comprobación de ACL independiente. El inventario local de solo lectura coteja metadatos de documentos y fotos con originales y contabiliza referencias externas, faltantes, alteraciones y candidatos sin referencia. No autoriza eliminación ni garantiza atribución si existen metadatos no interpretables o almacenamiento compartido; requiere servicios detenidos. El procedimiento `docs/aceptacion-beta-1.md` prepara el respaldo manual previo, restauración aislada y recorridos de los doce CU, sin resultados de aceptación ficticios. RNF-12 aún requiere automatización, retención, alertas y restauración medida; RNF-07 requiere carga real. Pendientes: catálogo normativo, política de campos publicables, proveedores externos, análisis antimalware, HTTPS, streaming, ACL Windows y pruebas de integración/aceptación. Sin migración ni dependencias nuevas.
