# Ciclo 2 — Avance 10: integración, optimización y estabilización

## Línea base y alcance

Avance 09 + corrección de permisos 036. Evidencia Windows recibida: 317 pruebas principales, 5 extracciones reales, migraciones 035 y 036 COMMIT, `ANALISIS C2 A09 OK` (conversación ficticia 37), 145 referencias documentales verificadas, 0 faltantes/inconsistentes/metadatos inválidos/externas/entradas no reconocidas, 2 archivos sin referencia. El JS único del A09 mide 590,17 kB (167,91 kB gzip). Los archivos sin referencia se conservan; su origen no está demostrado y no se autoriza eliminación. Esta entrega no modifica el diseño físico, las migraciones aplicadas, dependencias, contraseñas ni el remoto. No publica ni etiqueta la versión beta.2.

## Cambios

- `App`: carga diferida de `Access` solo al ingresar al área privada o abrir un enlace de credencial. El analizador de enlace pasa a un módulo pequeño y conserva el contrato y retiro del fragmento URL.
- `Access`: importaciones dinámicas por panel de negocio, conservando las comprobaciones `canOpen`, los props de autorización y el control de sesión. La campana y estructura de navegación siguen disponibles; no se precargan paneles privados. Dos paneles de PK06 comparten su módulo. Los chunks son código público estático, no un límite de seguridad: las API siguen verificando acceso.
- `ModuleBoundary`: Suspense con indicador bilingüe y límite de error acotado a la pantalla; no muestra errores internos ni reintenta operaciones automáticamente. Si falla un enlace de credencial, abrir el enlace original; si el chunk queda en estado de error, cerrar sesión y recargar. No confundir el indicador con la confirmación de una operación remota.
- PK07: se indica implementación parcial, no «en desarrollo» íntegramente. Al cambiar idioma se cancela reconocimiento local y se restablecen los controles. No se incorpora servicio de voz remoto.
- `test:bundle`: manifiesto Vite y comprobación del grafo estático transitivo; exige que 17 módulos de código sean entradas dinámicas alcanzables pero ajenas al grafo inicial. Umbral técnico provisional de 500.000 bytes para cada chunk JS y la suma de JS estático inicial. Se mantiene el umbral de advertencia de Vite; no es un SLA ni equivale a medir renderizado, CSS, imágenes, red o gzip. No se conocen los tamaños nuevos hasta ejecutar el build real.
- `beta:stabilize`: verifica migraciones 026–036 y aislamiento de 5433 con el lanzador existente, sin proveedor, importación o análisis de nuevas cargas. Reutiliza la regresión A06 (12 ámbitos), tareas A07 y fuentes A09 existentes. Localiza evidencia A09 por titular y nombre exacto de la fuente conversacional; comprueba bytes de los tres originales deterministas, texto de suma/promedio y asociación, estado de tres tareas y originales. Prueba ausencia de autorización anónima y denegación de conversación/original ajenos en seis cuentas ficticias; comprueba cierre de las sesiones, incluidas las creadas por A06. El envoltorio prohíbe POST de negocio, PATCH/DELETE y carga binaria; solo se autorizan GET y POST de inicio/cierre de sesión. Las lecturas pueden escribir auditoría. Genera informe JSON sin tokens, contraseñas, contenido de conversaciones ni rutas de originales. Inventario antes/después: 0 incidencias críticas, referencias verificadas y conteos estables; admite como excepción documentada hasta dos archivos sin referencia, no nuevos huérfanos durante la prueba. No cambia el significado de `beta:inventory`, que considera un huérfano incidencia.

## Verificaciones en el entorno de desarrollo

326 pruebas principales superadas (317 + 9); 5 extracciones reales; TypeScript de backend y frontend; compilación backend. El verificador de manifiesto se prueba con grafo sintético (incluye importación estática accidental, tamaño excesivo, dependencia ausente). Escenario de API simulado: 6 cuentas, 3 tareas, 3 originales, cierre de sesiones, fallo de original alterado o nuevo huérfano. Se agregan 2 casos Playwright (desktop/mobile en la configuración existente) para ausencia de carga anticipada y recuperación ante error de chunk; pendientes de ejecución. Vite Linux no compila por falta de `@rollup/rollup-linux-x64-gnu` en dependencias Windows, no se modifica el entorno original ni se declara medida de bundle. PostgreSQL y navegador reales no ejecutados aquí.

## Aceptación Windows (no ejecutar migraciones de nuevo)

Desde raíz y con backend/trabajadores detenidos, 5433 puede estar activo:

```powershell
git apply --check "$env:USERPROFILE\Downloads\Ciclo_02_Beta_avance_10.patch"
git apply "$env:USERPROFILE\Downloads\Ciclo_02_Beta_avance_10.patch"
npm test
npm run typecheck
npm run build
npm run test:bundle
npm run test:import-extraction
npm run beta:stabilize
npm run beta:regression
npm run beta:quality
```

Detenerse si falla un comando. Esperados: 326/326, 5/5, `BUNDLE C2 A10 OK`, `ESTABILIZACION C2 A10 OK`, `REGRESION OK`, `CALIDAD API B30 OK`. A10 solicita credenciales habituales y `PROBAR-5433` por inicio de sesión/auditoría real, no altas institucionales. `beta:regression` cambia cuatro temas de una cuenta ficticia y restaura la preferencia; `beta:quality` mide 4 sesiones y 10 sesiones/100 visitantes, cinco rondas, 570 solicitudes de carga API de rutas de Beta 1; no equivale a medir todos los módulos nuevos ni extremo a extremo. Se conserva como evidencia previa la concurrencia de reservas A04. No repetir los modos de altas A01–A09 para no acumular datos. Si una evidencia ficticia ya no está en los límites de selección (primeras 25 tareas, hasta 25 conversaciones A09), no se recrea automáticamente.

Prueba de navegador con API simulada, si Chromium Playwright ya está disponible y el puerto 5173 está libre:

```powershell
npm run test:e2e -- tests/e2e/lazy-modules-c2a10.spec.ts
```

Ejecutar suite completa `npm run test:e2e` en aceptación de UI y registrar cualquier fallo por separado, no sustituye PostgreSQL real. No se modifica la configuración de navegador ni se descarga automáticamente otro navegador.

## Matriz de evidencia y pendientes (Cap. 5, GRUPO #6 - FINAL TG1)

| Requisito | Evidencia acumulada / A10 | Pendiente de cierre del requisito |
|---|---|---|
| RF-19 / CU-24 | Búsqueda convencional, período exacto, permisos, metadatos/originales, 12 ámbitos A06 y regresión A10 | Búsqueda semántica e indexación documental; conjunto de frases equivalentes |
| RF-29 / CU-30 | Extracción local, revisión, confirmación y corrección piloto de investigaciones, idempotencia, cancelación, preservación de originales A07/A10 | Otros destinos, OCR, variantes representativas históricas, aislamiento/antimalware y evaluación de extracción |
| RF-23 / CU-31 | Chat privado, consulta convencional autorizada, adjuntos separados, revisión y voz local experimental, indisponibilidad controlada | Modelo real de conocimiento general, resumen semántico, voz real, adjuntos múltiples y documentos institucionales como contexto |
| RF-25 / CU-31 | Conteo filtrado, cálculos Excel con precisión decimal, extremos asociados, fuentes, incertidumbre y solo lectura | Análisis de cartas/CV/equivalencias, recomendaciones evaluadas, otros cálculos y escenarios RF-25 |
| RNF-01/02/03/14 | Permisos, titularidad, originales, no proveedor externo, confirmaciones, concurrencia, inventario 145/145 previo | HTTPS, validación infraestructura y respaldo, antimalware, pruebas negativas/IA completas; dos huérfanos por revisar |
| RNF-04/05/08/13 | Adaptador desacoplado simulado, servicios convencionales sin modelo, código modular y regresión | Fallo de proveedor real, costes/invocaciones y evaluación integral de dependencias y herramientas |
| RNF-06/07, RIU-12 | Carga diferida, presupuesto JS y medición API del escenario B30 | Medición real de nuevo bundle, latencias de nuevos módulos, red real, descargas, IA, end-to-end y carga concurrente de todos los módulos |
| RNF-09/10/11, RIU-11 | Interfaz bilingüe, temas, navegación, fallback de carga y pruebas automatizadas previas | Aceptación por usuarios, foco/teclado/contraste/reflujo, Chrome/Edge/Firefox/Safari disponibles y anchuras 360/768/1280, voz y accesibilidad WCAG 2.2 aplicable |
| RNF-12/15 | Inventario, mecanismo de respaldo y verificación previa | Medio físicamente independiente, restauración, política 30 días, RPO 24h/RTO 4h, disponibilidad, monitoreo y correo/push real |
| RNF-16 | Aislamiento, citas autorizadas y cálculo verificable, pruebas de no escritura | Evaluación versionada de calidad IA con revisión humana, ataques de instrucciones, revocación, recomendaciones, proveedor real |

RF-17: catálogo de modalidades de titulación pendiente; RF-18: criterio institucional definitivo de vinculación pendiente. Los CU-18–23, 25–26 (Ciclo 3) y 32–34 (Ciclo 4) no se implementan en A10. El criterio formal de los RF, RNF y RIU anteriores no queda satisfecho íntegramente por superar pruebas parciales.

## Recorrido manual antes de consolidar Beta 2

- Portal (sin sesión), tema claro/oscuro/azul marino/auto e idioma ES/EN, publicaciones y descarga autorizada. Herramientas de desarrollo: conservar evidencia de carga inicial y chunks al navegar, no copiar tokens ni credenciales. Verificar recuperación ante pérdida de red sin reenviar formularios.
- Director de aceptación y cuenta B24 con menos permisos: navegación y accesos directos, consulta de A01–A06, historial y originales existentes A07–A09; no realizar cambios sobre datos reales. Comprobar que contenido privado desaparece al cerrar sesión. Probar pantalla móvil 360px, tableta 768px, escritorio 1280px, teclado, foco, errores y estados de carga. Si se requiere activar análisis/carga, solo con archivos sintéticos confiables, opt-in explícito de los avances previos y desactivar al terminar.
- Voz: en navegador que exponga SpeechRecognition.available con proceso local e idioma ya disponible, iniciar captura de frase ficticia, revisar texto sin envío automático, editar, cancelar, cambiar idioma y probar síntesis local. Si no se dispone de voz local, comprobar que chat sigue operativo y registrar voz pendiente, no activar reconocimiento remoto ni instalar paquetes sin consentimiento. El resultado equivalente escrito/hablado requiere prueba real.
- Los dos archivos sin referencia se mantienen; sin eliminación ni reasociación artificial. Respaldo y restauración en volumen independiente, solo tras disponer de infraestructura autorizada. No se exige eliminar huérfanos para validar regresión; sí se documenta riesgo y no se declara cierre completo de integridad/restauración.

No se cambia versión en package.json ni se crea commit/push/tag. `v0.1.0-beta.2` será candidata local tras resultados, aceptación manual y decisión explícita sobre los requisitos parciales.

## Corrección del verificador tras la aceptación Windows del 03/12/2026

Evidencia recibida: 326/326 pruebas, 5/5 extracciones, typecheck y build correctos; entrada JS 248,69 kB (78,06 kB gzip) frente a 590,17 kB (167,91 kB gzip), 19 chunks, sin advertencia de tamaño. `test:bundle` falló con «Módulo diferido ausente: Access», aunque el build produjo `Access-Bs3C3CdW.js` (55,01 kB). No se recibió el contenido del manifiesto real; la causa exacta de la representación no está confirmada. Se corrige el supuesto de que todas las entradas dinámicas tienen necesariamente clave `/Nombre.tsx` y `isDynamicEntry: true`: se reconoce clave o `src` normalizados, o nombre exacto y archivo JS con hash si no hay fuente identificable. Se exige una arista dinámica alcanzable desde la entrada, ausencia del archivo en el cierre estático inicial, candidato único y tamaño comprobado. No se modifica el presupuesto de 500.000 bytes, la configuración Vite ni el frontend.

La estabilización real ya pasó (`ESTABILIZACION C2 A10 OK`): 9/9 sesiones cerradas, 27 denegaciones, 3 originales conversacionales, 3 tareas de importación, inventario 145/145 antes y después y 2 huérfanos conservados. No se requiere repetirla para esta corrección del verificador. Las pruebas de corrección son sintéticas; el manifiesto Windows existente debe comprobarse con `npm run test:bundle`. Después ejecutar `npm run beta:regression` y `npm run beta:quality` si el verificador pasa. No repetir migraciones ni compilación si `frontend/dist` conserva el build A10. Aceptación de navegador y voz pendientes. No crear etiqueta de versión todavía.
