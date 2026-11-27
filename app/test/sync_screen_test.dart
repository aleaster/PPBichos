import 'dart:io';

import 'package:app_bichos/offline/report_queue.dart';
import 'package:app_bichos/offline/sync_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('shows empty state and a visible sync action', (tester) async {
    final root = (await tester.runAsync(
      () => Directory.systemTemp.createTemp('sync_screen_'),
    ))!;
    final queue = ReportQueue(
      directory: Future.value(root),
      currentUid: () => 'owner',
      send: (_, _, _, _) async {},
    );
    await tester.pumpWidget(
      MaterialApp(
        locale: Locale('es'),
        supportedLocales: [Locale('es')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: SyncScreen(queue: queue),
      ),
    );
    expect(find.text('Sincronización'), findsOneWidget);
    expect(find.text('Sincronizar ahora'), findsOneWidget);
    expect(find.text('Todavía no hay reportes guardados'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    queue.dispose();
    await tester.runAsync(() => root.delete(recursive: true));
  });

  testWidgets('shows failed report details and updates after retry', (
    tester,
  ) async {
    final root = (await tester.runAsync(
      () => Directory.systemTemp.createTemp('sync_details_'),
    ))!;
    var online = false;
    late final ReportQueue queue;
    await tester.runAsync(() async {
      queue = ReportQueue(
        directory: Future.value(Directory('${root.path}/queue')),
        currentUid: () => 'owner',
        send: (_, _, _, _) async {
          if (!online) throw const SocketException('offline');
        },
      );
      final photo = await File('${root.path}/photo').writeAsBytes([1]);
      await queue.enqueue({'nombre_sitio': 'Bosque de prueba'}, photo);
      await queue.sync();
    });
    await tester.pumpWidget(
      MaterialApp(
        locale: Locale('es'),
        supportedLocales: [Locale('es')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: SyncScreen(queue: queue),
      ),
    );
    expect(find.text('Bosque de prueba'), findsOneWidget);
    expect(find.text('No se pudo enviar'), findsOneWidget);
    expect(
      find.textContaining('Sin conexión con el servidor.'),
      findsOneWidget,
    );
    online = true;
    await tester.runAsync(() => queue.sync());
    await tester.pump();
    expect(find.text('Enviado'), findsOneWidget);
    expect(find.text('0 pendientes · 1 enviados'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    queue.dispose();
    await tester.runAsync(() => root.delete(recursive: true));
  });
}
