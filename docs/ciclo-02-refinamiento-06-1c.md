# Ciclo 02 — Beta, R06.1c

Base: R06.1b, migración 038 aplicada en aceptación y corrección del selector de historial (anclaje `^Conversación #`). R06.1b registra 375/375 pruebas de código, 104/104 Playwright y 17/17 aceptación manual informada. Este complemento no modifica las condiciones aceptadas, el esquema físico, las credenciales, el proveedor ni los permisos concedidos.

## Presentación

- Burbuja del usuario alineada a la derecha y azul semántico independiente en claro, oscuro, azul marino y automático. Texto y metadato de fecha con contraste calculado de al menos 4,5:1 para los colores definidos. El asistente conserva la superficie de su tema y la alineación izquierda.
- Se retira la impresión de `m.modelo` en la conversación normal. Se conserva el modelo persistido en el backend; no se elimina la advertencia de IA externa ni la identificación del proveedor en condiciones de uso.

## Piloto de consulta natural (CU31/CU24)

En Consulta institucional, si CU24 y lectura docente están autorizados, el catálogo habilita el modo natural piloto. Se escribe o dicta la consulta y se pulsa Enviar. `POST /asistente/conversaciones/:id/interpretar` recibe exclusivamente texto, idioma y versión. El servidor exige permiso CU31, condiciones vigentes, conversación propia y versión actual. La gramática determinista cerrada admite solicitudes individuales docentes en una gestión académica explícita, tipo (suplencia, interinato, año sabático) y estado (aceptado, rechazado, pendiente), en frases reconocidas en español e inglés, con intención de listar o contar registros. Ejemplo: «Quiero saber la lista de solicitudes de docentes que se hayan presentado en la gestión 2026.»

No es un intérprete universal de lenguaje natural ni una inferencia mediante Groq. No interpreta negaciones, nombres, combinaciones de ámbitos, períodos múltiples, solicitudes de escritura ni conteos de personas distintas. Ante una pregunta incompleta o no admitida devuelve aclaración y no crea turno ni consulta registros. El usuario modifica el texto o utiliza Filtros manuales (los doce ámbitos existentes según sus permisos). La aclaración no simula una respuesta de IA y no se guarda como turno. No se infieren años o períodos; año civil de presentación y gestión académica no son equivalentes. El reconocimiento de voz usa las autorizaciones y el proveedor ya existentes, exclusivamente con audio ficticio en la Beta.

Una interpretación correcta devuelve criterios tipados. La interfaz utiliza el envío institucional existente, que vuelve a validar condiciones, titularidad, versión, CU24 y permiso del ámbito antes de recuperar registros. Se añade el filtro opcional cerrado `naturalezaDocente` en búsquedas de registros docentes, con comparación exacta y parámetro SQL, para distinguir solicitud individual de cobertura. No se amplían privilegios ni se modifica SQL integrado o migraciones anteriores. Los registros sin período documentado no se atribuyen a una gestión. Se usa la misma procedencia, sello y revalidación del historial. No se envía texto institucional escrito/transcrito ni resultados a un modelo generativo externo. La transcripción externa de audio ficticio sigue siendo opcional y preexistente.

La respuesta expone criterios legibles, sin JSON en nuevos turnos. Se mantiene el máximo de cinco fuentes por respuesta; un listado no equivale a una enumeración completa, y un conteo cuenta registros, no docentes únicos. Las respuestas previas no se reescriben. R06.3 queda para la ampliación de ámbitos, intenciones, manejo de ambigüedad y resultados más completos; R06.2 conserva su alcance de navegación y acceso transversal.

## Verificación

Pruebas de código previstas: 381 (375 + 6). Playwright previsto: 26 ejecuciones del asistente (22 + 4), 108 de regresión. La aceptación real debe comprobar consulta clara, consulta sin gestión, criterios múltiples o desconocidos, modo manual, permiso docente revocado, comparación con el módulo de solicitudes, texto transcrito editable, cuatro temas, ocultación del identificador del modelo, conservación del historial, y persistencia de las condiciones ya aceptadas. No aplicar migraciones nuevas. La base de prueba sigue en 5433.
