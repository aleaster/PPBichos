import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:app_bichos/main.dart';
import 'package:app_bichos/preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:app_bichos/ui_components.dart';

void main() {
  testWidgets('Valida antes de conectar', (tester) async {
    await tester.pumpWidget(const AppBichos());
    await tester.tap(find.text('Iniciar sesión'));
    await tester.pump();
    expect(find.text('Escribe tu correo electrónico'), findsOneWidget);
    expect(find.text('Escribe tu contraseña'), findsOneWidget);
  });
  testWidgets('Acceso en pantalla pequeña', (tester) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const AppBichos());
    await tester.showKeyboard(find.byType(TextFormField).first);
    await tester.pump();
    await tester.ensureVisible(find.text('Iniciar sesión'));
    expect(tester.takeException(), isNull);
  });
  testWidgets('Aplica y conserva tema, idioma y tipografía', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final storage = await SharedPreferences.getInstance();
    final preferences = AppPreferences(storage);
    await tester.pumpWidget(AppBichos(preferences: preferences));
    await tester.tap(find.byTooltip('Preferencias'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Español'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('English').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Default'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Large').last);
    await tester.pumpAndSettle();

    final reloaded = AppPreferences(storage);
    expect(reloaded.dark, isTrue);
    expect(reloaded.language, 'en');
    expect(reloaded.scale, 1.25);
    final context = tester.element(find.text('Preferences'));
    expect(Theme.of(context).brightness, Brightness.dark);
    expect(MediaQuery.textScalerOf(context).scale(16), 20);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Sign in'), findsOneWidget);
    await tester.tap(find.text('Forgot my password'));
    await tester.pumpAndSettle();
    expect(find.text('Send reset link'), findsOneWidget);
  });

  test('Formato numérico tolerante', () {
    expect(displayNumber('1.61438', 3), '1.614');
    expect(displayNumber(120, 1), '120.0');
    expect(displayNumber(null, 5), 'No disponible');
    expect(displayNumber('NaN', 5), 'No disponible');
  });
}
