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
