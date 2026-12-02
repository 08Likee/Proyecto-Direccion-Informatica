# Bitácora — avance 01 del ciclo 1

Fecha: 02/12/2026. Base del patch: repositorio vacío, supuesto por ausencia de código fuente. Arquitectura y stack acordados en conversación. SQL v0.7 copiado sin modificaciones; base de datos no ejecutada ni alterada.

## Cambios
- Inicialización del monorepo con backend NestJS y frontend React/Vite.
- Corte vertical de consulta textual pública PK06: tres capas y vista existente `transversal.vw_publicacion_vigente` con SQL parametrizado; BIGINT se expone como texto; sin acceso a tablas privadas ni rutas de almacenamiento.
- Propuesta de rol de lectura separado en base aislada. No se ha aplicado. Validar privilegios efectivos y campos públicos antes de uso.
- Diseño visual institucional responsivo: logo provisional, fotos proporcionadas, navegación, galería, preferencias públicas persistidas en navegador, textos ES/EN, foco visible y movimiento reducido. No se autorregistra usuario ni se simula disponibilidad.
- Mejora informada antes de aplicar: sistema de diseño común; decisión técnica de CSS nativo (no Tailwind todavía) para esta primera entrega. Categorías técnicas propuestas para filtro requieren contraste institucional.

## Evidencia y limitaciones
- Se ejecutaron los cuatro tests unitarios puros con Node en este entorno. Se verificó sintaxis TS/TSX por transpileModule y aplicabilidad Git en carpeta vacía. Ver registro en `docs/verification.txt`.
- No se dispone de dependencias npm ni PostgreSQL local; no se ejecutó build completo, typecheck con tipos reales, integración PostgreSQL ni Playwright. No se afirma que el portal funcione contra el servidor real ni que cumpla WCAG integralmente.
- No se entregan aún autenticación, roles, auditoría, solicitudes, correspondencia, notificaciones o administración de publicaciones. CU-29 es parcial. Descarga de adjuntos, enlace directo frontend y pruebas reales pendientes. El resto del ciclo debe construirse antes de generar patch de cierre.

# Avance 02 — acceso personal y mejora fotográfica

Base: Ciclo_01_Beta_avance_01.patch aplicado sin cambios locales en archivos afectados. No se cambia el SQL integrado ni se ejecuta SQL sobre ninguna base. Mejora solicitada: fondo fotográfico de facultad a ancho completo en sección galería, overlays distintos para claro/oscuro/automático; conserva galería y cabecera existentes. Pantalla de acceso con fotografía y tarjetas responsivas, perfil privado independiente de las preferencias públicas.

PK01: presentación (controller), negocio (service y validadores), datos (repository pg). Sesión opaca de 256 bits, hash SHA-256 de token persistido, credenciales scrypt-v1 con sal aleatoria y comparación segura; sesión por pestaña en memoria, vence en 8h (propuesta beta), recargar requiere autenticación nueva; sesión abandonada vence en servidor. Límite de intentos provisional en memoria (5/correo y 30/IP por 15 min, hasta 4 verificaciones simultáneas); no distribuido ni durable. Revalidación de cuenta activa, sesión y roles/permisos cada operación; el backend toma identidad de sesión, no del cliente. Usa READ COMMITTED y cerrojo v0.7 para operaciones M01. Auditoría básica de intentos de credenciales procesados, inicio/cierre y preferencias/nombre, sin secretos; no todos los intentos rechazados por formato/límite quedan auditados. No se crean permisos ni se atribuye autoridad institucional nueva. Rol técnico dedicado di_beta_seguridad, migración propuesta 002 solo para pruebas aisladas. Funcionalidad técnica CU03_ACCESO_BETA para auditoría, no un permiso. Semilla opcional ficticia sin rol ni permisos, no sustituye activación institucional.

Pendiente: políticas definitivas de credenciales, restricciones adicionales de acceso y limitación durable, bootstrap institucional, activación, recuperación, cambio de contraseña, fotografía, revocaciones por cambios de rol, sesiones abandonadas, auditoría completa y verificación de privilegios/seguridad real. No apto para producción. Se conserva el acceso público independiente. Pruebas puras 10/10; pruebas de navegador con API simulada y HTTP real definidas, no ejecutadas aquí; compilación y PostgreSQL pendientes. Patrones Repository e inyección de dependencias, sin imponer patrones innecesarios.
