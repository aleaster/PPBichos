import 'dart:io';

import 'package:app_bichos/onboarding/interactive_tour.dart';
import 'package:app_bichos/onboarding/tour_store.dart';
import 'package:app_bichos/ui_components.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() {
    interactiveTour.active = false;
    interactiveTour.paused = false;
    interactiveTour.index = 0;
    interactiveTour.onComplete = null;
  });

  test('completion persists across application restarts', () async {
    final root = await Directory.systemTemp.createTemp('interactive_tour_');
    try {
      final store = TourStore(directory: Future.value(root));
      expect(await store.hasSeenTour(), isFalse);
      await store.markSeen();
      expect(
        await TourStore(directory: Future.value(root)).hasSeenTour(),
        isTrue,
      );
    } finally {
      await root.delete(recursive: true);
    }
  });

  test(
    'only successful matching actions advance required interaction steps',
    () {
      final controller = InteractiveTourController();
      controller.start();
      controller.next();
      expect(controller.index, 0);
      controller.action('notebook.saved');
      expect(controller.index, 0);
      controller.action('login.entered');
      expect(controller.step.target, 'nav.notebooks');
      controller.dispose();
    },
  );

  test('dismissing a form returns the guide to its real open control', () {
    final controller = InteractiveTourController();
    controller.start(fromHome: true);
    controller.action('nav.notebooks');
    controller.action('notebook.opened');
    expect(controller.step.target, 'notebook.form');
    controller.panelClosed('notebook.', 'notebook.create');
    expect(controller.step.target, 'notebook.create');
    controller.dispose();
  });

  Future<void> draw(
    WidgetTester tester,
    Widget child, {
    Future<void> Function()? onComplete,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: Locale('es'),
        supportedLocales: [Locale('es')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        builder: (context, navigator) =>
            InteractiveTourHost(onComplete: onComplete, child: navigator!),
        home: Scaffold(body: child),
      ),
    );
    interactiveTour.start();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
  }

  testWidgets(
    'spotlight passes taps to the real target and blocks other controls',
    (tester) async {
      var targetTaps = 0;
      var outsideTaps = 0;
      await draw(
        tester,
        Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TourAnchor(
                id: 'login.guest',
                child: ElevatedButton(
                  onPressed: () {
                    targetTaps++;
                    interactiveTour.action('login.entered');
                  },
                  child: const Text('Control real'),
                ),
              ),
              const SizedBox(height: 48),
              TextButton(
                onPressed: () => outsideTaps++,
                child: const Text('Otro control'),
              ),
            ],
          ),
        ),
      );
      await tester.tapAt(tester.getCenter(find.text('Otro control')));
      await tester.pump();
      expect(outsideTaps, 0);
      await tester.tap(find.text('Control real'));
      await tester.pump();
      expect(targetTaps, 1);
      expect(interactiveTour.step.target, 'nav.notebooks');
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'exit persists the preference and leaves the original screen open',
    (tester) async {
      var completed = false;
      await draw(
        tester,
        const Center(
          child: TourAnchor(
            id: 'login.guest',
            child: Text('Pantalla original'),
          ),
        ),
        onComplete: () async {
          completed = true;
        },
      );
      await tester.tap(find.text('Salir de la guía'));
      await tester.pump();
      await tester.pump();
      expect(completed, isTrue);
      expect(interactiveTour.active, isFalse);
      expect(find.text('Pantalla original'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('guide remains usable with large text and a small viewport', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        locale: Locale('es'),
        supportedLocales: [Locale('es')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        builder: (context, navigator) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(1.4)),
          child: InteractiveTourHost(child: navigator!),
        ),
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: TourAnchor(
              id: 'login.guest',
              child: ElevatedButton(
                onPressed: () {},
                child: const Text('Entrar'),
              ),
            ),
          ),
        ),
      ),
    );
    interactiveTour.start();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('Salir de la guía'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'pausing for a native picker hides the overlay without advancing',
    (tester) async {
      await draw(
        tester,
        const TourAnchor(id: 'login.guest', child: Text('Destino')),
      );
      interactiveTour.pause();
      await tester.pump();
      expect(find.text('Empecemos en la app'), findsNothing);
      expect(interactiveTour.index, 0);
      interactiveTour.resume();
      await tester.pump();
      expect(find.text('Empecemos en la app'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'navigation destinations remain interactive inside their anchors',
    (tester) async {
      var selected = 0;
      await tester.pumpWidget(
        MaterialApp(
          locale: Locale('es'),
          supportedLocales: [Locale('es')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          builder: (context, navigator) =>
              InteractiveTourHost(child: navigator!),
          home: Scaffold(
            bottomNavigationBar: NavigationBar(
              onDestinationSelected: (value) {
                selected = value;
                interactiveTour.action('nav.notebooks');
              },
              destinations: const [
                TourAnchor(
                  id: 'nav.map',
                  child: NavigationDestination(
                    icon: Icon(Icons.map),
                    label: 'Mapa',
                  ),
                ),
                TourAnchor(
                  id: 'nav.notebooks',
                  child: NavigationDestination(
                    icon: Icon(Icons.book),
                    label: 'Bitácoras',
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      interactiveTour.start(fromHome: true);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      await tester.tap(find.text('Bitácoras'));
      await tester.pump();
      expect(selected, 1);
      expect(interactiveTour.step.target, 'notebook.create');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('fields inside the highlighted form accept input', (
    tester,
  ) async {
    final text = TextEditingController();
    await draw(
      tester,
      Center(
        child: TourAnchor(
          id: 'notebook.form',
          child: SizedBox(width: 260, child: TextField(controller: text)),
        ),
      ),
    );
    interactiveTour.index = interactiveSteps.indexWhere(
      (step) => step.target == 'notebook.form',
    );
    interactiveTour.notifyListeners();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    await tester.tap(find.byType(TextField));
    await tester.enterText(find.byType(TextField), 'Mi salida');
    expect(text.text, 'Mi salida');
    expect(interactiveTour.step.target, 'notebook.form');
    await tester.pumpWidget(const SizedBox());
    text.dispose();
  });

  test(
    'a rejected save returns the spotlight to the editable notebook form',
    () {
      final controller = InteractiveTourController();
      controller.start(fromHome: true);
      controller.action('nav.notebooks');
      controller.action('notebook.opened');
      controller.next();
      expect(controller.step.target, 'notebook.save');
      controller.invalidInput('notebook.form', validateNotebookName('')!);
      expect(controller.step.target, 'notebook.form');
      expect(controller.error, contains('nombre'));
      controller.dispose();
    },
  );

  testWidgets(
    'an empty notebook cannot advance and can be corrected in place',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final name = TextEditingController();
      await draw(
        tester,
        Column(
          children: [
            const SizedBox(height: 72),
            TourAnchor(
              id: 'notebook.form',
              validateNext: () => validateNotebookName(name.text),
              child: TextField(controller: name),
            ),
            TourAnchor(
              id: 'notebook.save',
              child: ElevatedButton(
                onPressed: () {},
                child: const Text('Guardar'),
              ),
            ),
          ],
        ),
      );
      interactiveTour.index = interactiveSteps.indexWhere(
        (step) => step.target == 'notebook.form',
      );
      interactiveTour.notifyListeners();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();

      await tester.tap(find.text('Continuar'));
      await tester.pump();
      expect(interactiveTour.step.target, 'notebook.form');
      expect(find.text(validateNotebookName('')!), findsOneWidget);
      await tester.enterText(find.byType(TextField), '   ');
      await tester.tap(find.text('Continuar'));
      await tester.pump();
      expect(interactiveTour.step.target, 'notebook.form');

      await tester.enterText(find.byType(TextField), 'Salida al bosque');
      await tester.tap(find.text('Continuar'));
      await tester.pump();
      expect(interactiveTour.step.target, 'notebook.save');
      expect(interactiveTour.error, isNull);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      name.dispose();
    },
  );
}
