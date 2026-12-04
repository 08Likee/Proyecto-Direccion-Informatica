# Ciclo 2 / Avance 02 — solicitudes docentes, resoluciones e invitaciones

## Referencias y línea base

- Documento oficial GRUPO #6 - FINAL TG1.docx, capítulo 5: CU-11 procesos 1–3, CU-12 procesos 1–3 y CU-13 proceso 4; capítulo 4 RF-12, RF-13, RF-04, RF-05, RF-22, RN-03 y RN-13.
- Modelo físico v0.7: tablas 24, 25, 27, 28, 29, 30 y 97, reglas D-30.4 y SA-03. No se añaden ni alteran tablas ni se modifica el instalador integrado.
- Avance 01 validado localmente: 198 pruebas, typecheck, build, migración 027 y `PERFILES C2 A01 OK` con perfil archivado 35. Avance 02 base aplicado según consola del responsable. Se conserva el pendiente de un archivo sin referencia detectado antes de la integración A01; no se elimina nada.

## Implementación

- CU-11: registro diferenciado de solicitudes individuales y necesidades de cobertura; consulta de identidades profesionales existentes o alta explícita de referencia sin inventar registro oficial, validación de periodos, modalidades y fechas, revisión de coincidencias con sello de instantánea, respaldo físico o digital, filtros, paginación, detalle, historial de actuaciones, rectificación de solicitudes pendientes y documentación adicional. Los respaldos permanecen separados del permiso de consulta.
- CU-12: Director vigente y permiso reservado; revisión de estado y sello de datos/respaldos, verificación de original digital o referencia física, aceptación o rechazo documentados, referencia de requisitos revisada manualmente para aceptar, decisión inmutable y aviso interno. No se ejecuta un nombramiento, contratación, salario, baja o modificación externa.
- CU-13 proceso 4: vinculación de perfil vigente a necesidad documentada, selección de CV exacto y verificación de original, referencia de invitación efectuada, resultado conocido o NULL, respaldo adicional contextual, control de coincidencias con justificación, actualización de resultado mediante comparación del valor anterior y auditoría. No envía invitaciones.
- Migración 028: catálogo y permisos nuevos, grants limitados, vista de auditoría, función de historia y avisos internos. Destino protegido 127.0.0.1:5433, base direccion_informatica_pruebas. Director como destinatario de nuevas solicitudes/rectificaciones; registrador de la solicitud como destinatario de resolución según permisos vigentes; se deriva del alta auditada porque el modelo no tiene columna de registrador en registro_docente. El trabajador existente revalida permisos al generar y al consultar los avisos. No se amplían canales externos.
- UI bilingüe reutiliza navegación, estilos, control de sesión y límites documentales existentes.

## Decisiones técnicas provisionales y limitaciones

- RF-12 deja pendientes reglas particulares; se habilita cobertura para interinato y suplencia como interpretación técnica provisional de aceptación, no norma oficial. Año sabático se trata como solicitud individual. La referencia manual de requisitos no equivale a verificación normativa automática.
- RF-13 deja pendiente catálogo institucional: ACEPTADA, RECHAZADA, SIN_RESPUESTA, CANCELADA; NULL = pendiente de respuesta. Valores de aceptación provisional conforme a propuesta anterior, sujetos a validación. Aceptar invitación no significa contratar.
- Los vínculos documentales usan originales nuevos o referencia física verificable; no se habilita reutilización arbitraria entre ámbitos. El historial presenta hasta 200 actuaciones recientes y la auditoría conserva cambios; no expone el contenido de CV o carta por simple búsqueda. Las coincidencias de invitación se validan al guardar y requieren justificación para repetir referencia. La búsqueda por contenido del CV y las recomendaciones de IA quedan para CU-24/CU-31, como parte del alcance transversal previsto.
- El permiso de resolución se concede inicialmente solo al Director; los demás permisos se asignan inicialmente al Director y pueden configurarse por las operaciones de roles existentes. No se modifican los roles B24.
- Verificación local del asistente: 219 pruebas (207 base + 12 nuevas) superadas, typecheck backend/frontend y compilación backend correctos. Las pruebas nuevas usan puertos simulados y verificaciones estáticas; no demuestran ejecución PostgreSQL real. No se declara el cierre del avance hasta verificar migración y prueba local `beta:faculty`. Compilación frontend y aceptación manual completa pendientes de Windows.

## Verificación local

Aplicar solo el patch complementario sobre `Ciclo_02_Beta_avance_02_base.patch`, ejecutar `npm test`, `npm run typecheck`, `npm run build`; luego aplicar migración 028 una vez en la instancia 5433, y ejecutar `npm run beta:faculty` con confirmación PROBAR-5433. El escenario crea un perfil ficticio con CV, dos solicitudes individuales y una cobertura, respaldos, una invitación y avisos; comprueba permisos, corrección, aceptación, rechazo, estado de cobertura, integridad de originales, CV exacto, auditoría e historial. Conserva evidencia. No repetir indiscriminadamente si falla; no se modifica 5432, no se ejecuta B24 ni se publican cambios remotos.
