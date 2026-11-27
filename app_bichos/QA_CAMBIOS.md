# QA de autenticación, accesibilidad y registros

## Preparación local

1. Desde `ProyectoBichos`, usa el entorno Python del backend con FastAPI, Uvicorn, Firebase Admin, Motor, asyncpg, SPARQLWrapper y las dependencias del modelo YOLO/TFLite. Mantén disponibles MongoDB, PostgreSQL con PostGIS y Fuseki. Usa bases y credenciales de QA.
2. Define `BICHOS_MONGO_URI`, `BICHOS_POSTGRES_URI` y `GOOGLE_APPLICATION_CREDENTIALS` en el entorno del proceso. El último valor es la ruta al JSON de la cuenta de servicio del proyecto Firebase de QA. Inicia FastAPI con `python -m uvicorn Main:app --host 0.0.0.0 --port 8001`.
3. Configura FlutterFire y los archivos nativos de Firebase para el mismo proyecto de QA. Desde `app_bichos`, ejecuta `flutter pub get` y `flutter run -d <device-id> --dart-define=BICHOS_API_URL=http://10.0.2.2:8001/api` para un emulador Android. En un dispositivo físico usa la dirección accesible del equipo y en un entorno compartido usa el endpoint HTTPS. Para iOS, compila en macOS con CocoaPods y un dispositivo compatible con iOS 15 o posterior. En Windows, Flutter requiere permisos de enlaces simbólicos para resolver los plugins.

## Casos de prueba

| Funcionalidad | Pasos y resultado esperado |
| --- | --- |
| reCAPTCHA | En el proyecto de QA, habilita Identity Platform, el proveedor Correo/Contraseña y la API de reCAPTCHA Enterprise. Configura `emailPasswordEnforcementState` en `AUDIT` y comprueba en Cloud Monitoring que login y registro producen tokens y evaluaciones. Cambia a `ENFORCE` en QA y vuelve a probar ambos formularios con una cuenta de prueba. Verifica que Firebase rechaza solicitudes de autenticación sin evaluación válida en el proyecto de QA. El SDK obtiene la señal automáticamente y la protección funciona mediante puntuación. |
| Recuperación | Desde el acceso, abre **Olvidé mi contraseña**. Valida un correo mal escrito, solicita el enlace para una cuenta de QA y comprueba que la respuesta de la app es genérica también para un correo desconocido. Abre el enlace por correo, cambia la clave en la pantalla HTTPS que aloja Firebase y prueba iniciar sesión con la nueva clave. Reabre el enlace usado y verifica que Firebase lo rechaza. Conserva el controlador de acción predeterminado en la plantilla de restablecimiento de Authentication. |
| Modo oscuro | Abre **Preferencias** desde el icono del acceso o el menú **Más opciones** en Inicio. Activa el tema oscuro, navega entre pantallas, cierra la app y vuelve a abrirla. Comprueba que conserva el tema y vuelve al claro. |
| Idioma | Selecciona **English**. Verifica acceso, navegación, preferencias, captura y registros en inglés. Reinicia la app y comprueba la persistencia. Cambia a español. Los nombres científicos, valores ingresados y otros datos de origen conservan su contenido. |
| Tipografía | Cambia entre **Pequeño**, **Normal** y **Grande**. Con una pantalla estrecha y el tamaño del sistema aumentado, revisa acceso, captura y detalle. Reinicia y confirma el tamaño elegido. |
| Tarjetas y detalle completo | Guarda dos hallazgos con nombres distintos, uno en una bitácora y otro sin ella. Añade nombre común, sitio, descripción larga y clima. Abre el listado local y, tras sincronizar, el listado de servidor y la bitácora. Toca una tarjeta y comprueba que el detalle muestra solamente ese hallazgo, con texto completo, ubicación, altura y ficha si existe. Verifica que puedes volver al listado y que siguen disponibles las acciones de edición y eliminación en los detalles del servidor. |
| Visor | Toca la foto en el detalle de servidor o en un registro local pendiente. Prueba acercar, alejar y desplazar la foto. Cierra el visor y comprueba que sigues en el mismo registro. En registros sincronizados, la foto se consulta desde el servidor. |
| Consolidado | Pulsa **Registro consolidado** en Inicio con una sesión activa. Verifica filas unitarias y de bitácora, busca por especie o sitio, cambia el filtro y recorre las páginas con más de 25 registros. Desplaza la tabla horizontalmente y abre un detalle con foto. Comprueba que una segunda cuenta ve sólo sus registros y que un invitado recibe el aviso para iniciar sesión. |

La activación de `ENFORCE` es una configuración del proyecto Firebase. Antes de aplicarla fuera de QA, valida cada plataforma que siga en uso. La documentación de Identity Platform cubre Android, iOS y Web para este flujo. [Configuración de reCAPTCHA Enterprise](https://docs.cloud.google.com/identity-platform/docs/recaptcha-enterprise)

La pantalla de contraseña nueva se abre en el navegador mediante el controlador de acciones alojado por Firebase. [Controladores de acciones por correo](https://firebase.google.com/docs/auth/custom-email-handler)

## Comprobaciones automáticas

- En `app_bichos`, ejecuta `flutter test`.
- En `ProyectoBichos`, ejecuta `python -m unittest discover -s tests`.

## Archivos modificados o creados

Rutas desde `ProyectoBichos`.

- Backend y pruebas de aislamiento de datos. `Main.py`, `tests/test_consolidated_reports.py`.
- Dependencias y compilación. `app_bichos/pubspec.yaml`, `app_bichos/pubspec.lock`, `app_bichos/android/app/build.gradle.kts`, `app_bichos/ios/Podfile`, `app_bichos/ios/Flutter/Debug.xcconfig`, `app_bichos/ios/Flutter/Release.xcconfig`, `app_bichos/ios/Runner.xcodeproj/project.pbxproj`.
- Autenticación y preferencias en `app_bichos/lib/`. `main.dart`, `auth_feedback.dart`, `login_screen.dart`, `register_screen.dart`, `password_recovery_screen.dart`, `preferences.dart`, `ui_components.dart`.
- Registros y navegación en `app_bichos/lib/`. `api_config.dart`, `home_screen.dart`, `bitacoras_screen.dart`, `detalle_bitacora_screen.dart`, `registros_unitarios_screen.dart`, `species_report_view.dart`, `report_photo.dart`, `consolidated_reports_screen.dart`, `offline/local_reports_screen.dart`, `offline/notebook_store.dart`, `offline/offline_reports.dart`, `offline/sync_screen.dart`, `onboarding/interactive_tour.dart`.
- Pruebas Flutter en `app_bichos/test/`. `widget_test.dart`, `species_report_view_test.dart`, `sync_screen_test.dart`, `interactive_tour_test.dart`.
- Esta guía. `app_bichos/QA_CAMBIOS.md`.
