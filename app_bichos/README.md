# app_bichos

## Recorrido de bienvenida

La primera apertura muestra una guía interactiva sobre las pantallas reales.
El fondo se oscurece y un borde animado destaca el control que se debe tocar.
La guía sigue la navegación, los formularios, la elección de foto, los guardados
y la pantalla de sincronización. Los pasos de acción avanzan únicamente al
recibir la confirmación de la operación, y los campos se pueden rellenar dentro
del área resaltada. Cámara, galería y selector de bitácora se usan normalmente.

Las bitácoras y reportes que se guarden durante la guía son datos reales y usan
la misma cola local. Al terminar o salir se persiste `interactive_tour_v2`.
La guía funciona sin Internet y se puede repetir desde Ayuda o desde
“Ver guía paso a paso” en el acceso. Al cerrar un formulario sin guardarlo, el
recorrido vuelve a su botón de apertura.

Pruebas: `flutter test test/interactive_tour_test.dart`.

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
