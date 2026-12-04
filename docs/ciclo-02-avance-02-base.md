# Ciclo 2 / Avance 02 — base técnica (parcial, no habilitada)

## Línea base

- Beta 1 + avance 01 + corrección SQL. Evidencia del responsable: 198/198 pruebas, typecheck y build completos en Windows, migración 027 confirmada, `PERFILES C2 A01 OK`, perfil ficticio 35 archivado.
- Inventario inmediatamente anterior a la última integración: 128 referencias, cero faltantes, inconsistencias, metadatos inválidos o referencias externas; un archivo sin referencia. Se mantiene pendiente diagnóstico y limpieza controlada; no se elimina ni modifica ningún archivo de aceptación.

## Trazabilidad y alcance

- Documento oficial `GRUPO #6 - FINAL TG1.docx`, capítulo 5: especificaciones completas de CU-11, CU-12 y CU-13; capítulo 4: RF-12, RF-13.
- Bitácora BD v0.7: D-30.4, tablas lógicas 24, 25, 27, 28, 29, 30, 97; SQL v0.7 (restricciones de contexto individual/cobertura, preservación de decisión, sustento documental, vinculación de CV exacto).
- CU-11: validaciones de naturaleza, tipo, identidad, fecha, periodo, modalidad, filtro y paginación; consulta parametrizada de registros, decisiones y metadatos documentales por separado.
- CU-12: validación de datos de decisión y confirmación, fecha coherente, respaldo exacto, referencia de requisitos revisada para aceptación (criterio técnico provisional; RF-12 deja reglas particulares pendientes), huella de instantánea que incluye respaldos. No se registra ninguna decisión todavía.
- CU-13 proceso 4: validación de invitación efectivamente realizada, referencia, contexto, necesidad, perfil y CV específicos, resultado desconocido (NULL) o valor de catálogo suministrado. No se registra ninguna invitación ni se envía correo todavía.
- Los tipos admisibles de cobertura y resultados de invitación se suministran explícitamente a los validadores. Los valores usados en pruebas son ficticios, no constituyen aprobación institucional. RF-13 declara pendientes los resultados de invitación. No se introduce catálogo institucional definitivo.

## Estado de integración

Se incorporan el modelo de dominio y el repositorio de lectura sin registrar controladores o proveedores en el módulo. No hay cambios de comportamiento de la aplicación, permisos, tablas, migraciones, configuración, frontend ni base de datos. No es un avance funcional cerrado. Quedan pendientes servicios y controles de autorización, escrituras transaccionales, revisión de coincidencias, documentos originales, historial, aviso interno con revalidación, interfaz, permisos técnicos y funcionales, integración real y aceptación. El soporte de análisis IA se incorpora con CU-31 según planificación.

## Verificación

Se ejecutaron 207 pruebas automatizadas (198 de regresión y 9 nuevas), typecheck de los dos proyectos y build backend. Las pruebas del repositorio emplean un cliente simulado; no demuestran ejecución SQL real ni permisos. Compilación frontend en Linux no reejecutada; no se modifica frontend. No se aplica ninguna migración en esta entrega parcial.
