# Revisión UI/UX

| Problema identificado en el código | Mejora aplicada |
| --- | --- |
| Login rígido con riesgo de desbordamiento al abrir el teclado | Formulario desplazable, zona segura y ancho máximo |
| Falta de validación y ayudas de escritura | Errores junto a los campos, autocompletado, acciones de teclado y visibilidad de contraseña |
| Acciones que desaparecen durante el envío | Botón deshabilitado con indicador y texto de progreso |
| Estilos sin jerarquía consistente | Tema compartido para colores, superficies, campos y botones |
| Título fijo al cambiar de sección | Título correspondiente a la pestaña activa |
| Botones sin explicación | Etiquetas accesibles y botón «Nuevo hallazgo» con texto |
| Controlador de ubicación sin asociar al mapa | Controlador conectado al widget existente |
| Listas vacías sin orientación | Instrucciones y acción para crear la primera bitácora |
| Fallos de carga mostrados como vacío o carga interminable | Estado de error diferenciado con reintento |
| Tarjetas finales cubiertas por botones flotantes | Espacio inferior adicional |
| Diálogos y selectores con riesgo de desbordamiento | Diálogos desplazables y selector expandido |
| Coordenadas de tipo texto pueden romper las fichas | Formato numérico tolerante en ambas vistas |

## Alcance

Se conservan URLs, endpoints, cabeceras y campos de peticiones. No se modifican backend, dependencias, configuración de Firebase ni configuración de plataformas. Se mantienen los proveedores de mapas, ubicación, imágenes y taxonomía.

## Validación

Se reemplazó el test de contador obsoleto, que usaba una clase inexistente, por comprobaciones de validación, pantalla pequeña y formato numérico.

Validación posterior: se instaló Flutter 3.50 con Dart 3.14 y se corrigieron las rutas locales del SDK. Las tres pruebas de `flutter test --no-pub` pasaron. `flutter analyze --no-pub` reportó 37 avisos (36 informativos y una declaración sin uso), sin errores de compilación.

La versión web se ejecutó en Edge en `http://localhost:8080` y se verificó visualmente la pantalla de acceso. No se probó el inicio de sesión con una cuenta ni el flujo completo de captura.

La compilación Android quedó pendiente: Gradle 8.14 del proyecto es inferior al mínimo 9.3.1 de Flutter 3.50. Se conservó la versión de Gradle del proyecto. Para Android se debe usar una versión de Flutter compatible con el proyecto o realizar una migración de la cadena de compilación.
