# Entorno de aceptación Beta 1 (Windows, Avances 25–26)

Solo para el cluster existente `%LOCALAPPDATA%\DI_Beta1_Aceptacion_PG16\data`, PostgreSQL 16, puerto 5433, base `direccion_informatica_pruebas` y perfil `%LOCALAPPDATA%\DI_Beta1_Aceptacion_Archivos`. No inicializa, restaura, migra ni carga datos. No modifica `.env`, no guarda contraseñas técnicas. Mantener el entorno 5432 separado. El lanzador usa PowerShell con política de ejecución limitada al proceso del script; no modifica la política del equipo. El frontend se inicia por separado.

| Comando desde raíz | Operación |
| --- | --- |
| `npm run beta:status` | Si 5433 está disponible, consulta identidades, conteos y periodos B24; muestra PID del listener 3000 si existe y conexiones observadas por rol en 5433. No arranca servicios. |
| `npm run beta:inventory` | Con backend y otros trabajadores detenidos, inicia 5433 si hace falta y comprueba las referencias y los archivos por tamaño y SHA-256. No borra ni repara. |
| `npm run beta:regression` | Con backend y otros trabajadores detenidos, inicia 5433 si hace falta, compila backend, valida las seis credenciales del archivo local y usa una API efímera propia para verificar seis sesiones, perfiles, catálogos según permisos, cierre y revocación, y detalles de publicaciones vigentes B24. En la primera cuenta ficticia comprueba los cuatro temas vía API y restaura la preferencia original en `finally`; ante interrupción abrupta, revisar esa preferencia manualmente. Genera sesiones, auditoría y puede procesar avisos internos pendientes; no crea cuentas ni modifica contraseñas, solicitudes o publicaciones. |
| `npm run beta:start` | Comprueba el puerto 3000 libre, inicia el cluster si hace falta, compila backend, valida ambos destinos, roles limitados, migración 026 y marcadores B24, y arranca Nest en primer plano con comprobaciones estrictas, sin cargar `.env`. |
| `npm run beta:stop` | Después de Ctrl+C en el backend y de detener todos los trabajadores, detiene ordenadamente únicamente el cluster identificado con puerto 5433. No mata procesos por PID ni detiene el frontend. |

Cada consulta/arranque solicita las dos contraseñas técnicas de 5433 sin mostrarlas. No requiere exportarlas en la terminal padre. Los canales correo y push externos quedan desactivados y el buzón local activado. No utilizar `npm run dev:backend` para aceptación. El comando histórico `beta:inventario -- --backend-detenido` queda reservado a 5432 y rechaza el perfil de aceptación. Si se ocupa el puerto 3000, no se inicia otra API ni se termina el proceso existente automáticamente. Si el cluster no puede iniciarse, conservar el registro `postgresql.log`; no borrar `postmaster.pid` ni reinicializar la base.

## Validación inicial del Avance 25

1. Detener el backend anterior y cualquier trabajador temporal; mantener el frontend o iniciarlo al final.
2. Ejecutar `npm test`, `npm run typecheck`, `npm run build`.
3. Ejecutar `npm run beta:inventory`, esperar `inventarioCompleto: true`, sin faltantes, alteraciones, metadatos inválidos, archivos sin referencia, externos ni entradas desconocidas. La carga inicial tenía 120 archivos B24; el total actual puede incluir documentos adicionales de pruebas manuales. Revisar aparte ACL NTFS con `icacls "$env:LOCALAPPDATA\DI_Beta1_Aceptacion_Archivos\.di-beta-archivos"`. No se verifica automáticamente la política de ACL ni se cambia ninguna.
4. Ejecutar `npm run beta:regression`. Debe finalizar con `REGRESION OK: 6/6 sesiones, cuatro preferencias verificadas y restauradas en una cuenta ficticia, ambos catalogos y ... detalles publicos B24.` Si una contraseña o rol fue cambiado durante las pruebas, no restablecerlo automáticamente: revisar la discrepancia. La regresión no equivale a aprobación manual integral.
5. Ejecutar `npm run beta:start` y, en otra terminal, `npm run dev:frontend`. Con el backend activo se puede consultar `npm run beta:status` desde otra terminal; el número de conexiones observadas no garantiza por sí solo la identidad de un listener ajeno. La prueba efímera evita esa ambigüedad.

Los periodos B24 conservan su nomenclatura ficticia; el catálogo institucional definitivo se acordará aparte. No duplicar ni recargar periodos. El mensaje de interfaz distingue catálogo vacío, carga y consulta fallida. Los cambios visuales y la aceptación de otros flujos corresponden a los avances siguientes. Si faltan registros, preservar la evidencia e investigar; no modificar la base original.

## Avance 26: preferencias de apariencia

Antes de `beta:start` o `beta:regression`, detener backend y trabajadores y ejecutar manualmente la migración `database/migrations/026_temas_visuales_beta.sql` con `psql -h 127.0.0.1 -p 5433 -U postgres -d direccion_informatica_pruebas -W -f database/migrations/026_temas_visuales_beta.sql`. Se recomienda respaldo de aceptación previo; la migración comprueba puerto, dirección, base y propietario, es transaccional y no se aplica al 5432. No se ejecuta por el lanzador. El antiguo OSCURO explícito se conserva como AZUL_MARINO; AUTOMATICO sigue claro/oscuro del sistema. La marca de restricción evita reconversión en una segunda aplicación.

El frontend conserva las preferencias públicas anteriores mediante una clave local versionada. Las preferencias privadas se confirman a través de la API. La hoja `frontend/src/design-system.css` concentra paletas y controles. No se modificó la estructura de tablas ni el SQL integrado v0.7; el despliegue posterior fuera de aceptación requerirá una migración autorizada en su destino.
