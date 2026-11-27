# Reportes y bitácoras sin conexión ni sesión

En el acceso se puede elegir `Continuar sin sesión`. Tanto las bitácoras como
los reportes se guardan en el teléfono, sin autenticar ni consultar el servidor.
Los registros locales se pueden consultar en Mis registros y las bitácoras
locales en Mis bitácoras. Las bitácoras locales también aparecen en el selector
de la captura, incluso sin Internet.

Los datos de invitado se vinculan a la primera cuenta con la que se inicia
sesión; esta asignación se persiste antes de enviar y no cambia al usar otra
cuenta. El envío al backend requiere conexión y autenticación. Primero se
envían las bitácoras y se guarda su ID remoto; después se envían sus reportes
usando ese ID. Si falla una bitácora, sus reportes permanecen en espera.

Cada captura se guarda primero en el directorio privado de soporte de la app,
con una copia de la foto y los campos del reporte. No depende del archivo
temporal de la cámara. Los metadatos se publican mediante renombrado después
de guardar ambos archivos. Solo se elimina el pendiente tras recibir
`200` con `exito: true` del backend.

La cola intenta enviar al guardar, al entrar en Home, al volver al primer
plano y cada 30 segundos mientras el proceso siga activo. Los errores de red,
autenticación o servidor conservan el reporte para el próximo intento.
Los envíos son secuenciales. Los datos creados con sesión pertenecen al UID
que los creó; los de invitado se asignan como se explica arriba.
Un usuario distinto no envía los pendientes de otra cuenta. No se guardan tokens.
La barra superior siempre muestra el acceso `Sincronizar`. Abre una pantalla
con pendientes e historial de enviados: estado por reporte, sitio, descripción,
fecha de captura, intentos, último intento, confirmación y último error.
Permite reintentar un reporte o toda la cola y muestra el envío en curso.
El estado y los intentos sobreviven al reinicio. Tras confirmar el envío se
elimina la foto local y se conservan los metadatos para el historial.

## Alcance

- Se aplica a la creación de bitácoras y reportes con fotografía, coordenadas y campos de captura.
- El GPS debe estar disponible; no necesita Internet para obtener coordenadas.
- Las bitácoras remotas consultadas se guardan en caché por cuenta.
  Ediciones, borrados y mapas no tienen cola offline.
- La altura se toma del GPS para guardar sin esperar servicios externos.
- Con la app cerrada o suspendida no se garantiza ejecución. Retoma al abrirse.
  Para ejecución con la app cerrada se necesita integrar tareas nativas de Android/iOS.
- Un rechazo permanente del servidor conserva el reporte y muestra un aviso;
  se puede consultar y reintentar desde la pantalla de sincronización;
  todavía no hay edición ni eliminación de pendientes.
- Desinstalar la app o borrar sus datos elimina los pendientes locales.

## Backend y despliegue

Actualizar también `ProyectoBichos/Main.py` en el servidor antes de distribuir
el cliente. No se ha desplegado desde este entorno.
El campo multipart `id_cliente` es estable en los reintentos. El backend deriva
el ID usando también el UID y serializa el guardado con un bloqueo transaccional
de PostgreSQL. Si MongoDB y PostGIS ya tienen ese reporte, devuelve confirmación
sin insertarlo otra vez. Si un fallo dejó solo MongoDB, recupera el guardado.
Clientes antiguos pueden omitir `id_cliente`. La creación de bitácoras también
acepta `id_cliente` y usa una operación atómica por ID para deduplicar reintentos.

Verificar en la base de datos de destino que `id_reporte` admita los nuevos IDs
de 72 caracteres (`reporte_` y un SHA-256 hexadecimal) y que `id_bitacora` admita
73 caracteres (`bitacora_` y un SHA-256 hexadecimal). No se dispone del esquema
SQL en este repositorio para comprobarlo. MongoDB y PostgreSQL no comparten
una transacción distribuida; la recuperación se produce al reintentar.
La IA continúa usando las tareas existentes de FastAPI, sin una cola durable de IA.

Se usa `path_provider` para ubicar el almacenamiento privado de la aplicación:
https://pub.dev/packages/path_provider

## Validación

Desde `app_bichos`: `flutter test`.
Desde `ProyectoBichos`: `python -m unittest discover -s tests`.
Las pruebas de backend usan dobles de bases de datos; no arrancan YOLO ni servicios externos.

Prueba de aceptación en dispositivo:

1. Sin sesión, activar modo avión y elegir `Continuar sin sesión`.
2. Crear una bitácora, obtener ubicación GPS y registrar una foto asociada.
   Comprobar ambos pendientes y sus detalles en Sincronización.
3. Cerrar y abrir la app todavía sin Internet: el pendiente debe conservarse.
4. Restaurar conexión: sin sesión conserva los datos. Iniciar sesión; se debe
   enviar primero la bitácora y luego el reporte dentro del siguiente ciclo.
5. Verificar en el servidor que foto, campos y coordenadas coinciden.
6. Simular pérdida de respuesta después de guardar en el servidor: el siguiente
   intento debe confirmar el mismo ID, sin crear otro reporte.
7. Cambiar de cuenta: los pendientes solo se envían al volver a su cuenta original.

Pendiente validar este recorrido en Android/iOS y contra los servicios reales.
