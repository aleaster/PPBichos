import 'package:app_bichos/species_report_view.dart';
import 'package:app_bichos/report_photo.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('shows valid server coordinates and explains missing locations', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('es'),
        supportedLocales: [Locale('es')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 390,
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    SpeciesReportView(
                      report: {
                        'bicho_ia': 'Canthon',
                        'nombre_sitio': 'Bosque del campus',
                        'fecha_creacion': '2026-11-23T12:00:00Z',
                        'fecha_modificacion': '2026-11-25T12:00:00Z',
                        'descripcion': 'Observado bajo la hojarasca',
                        'latitud': '4.61234',
                        'longitud': -74.09876,
                        'altitud': '2518.6',
                        'altura': 0,
                      },
                    ),
                    SpeciesReportView(
                      report: {
                        'bicho_ia': 'Ontherus',
                        'latitud': 'NaN',
                        'lat': 0,
                        'lon': '0',
                        'altura': 0,
                      },
                    ),
                    SpeciesReportView(
                      localTitle: 'Dichotomius',
                      localStatus: 'Guardado localmente',
                      report: {
                        'nombre_sitio': '  ',
                        'latitud': '91',
                        'altura': 'NaN',
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.text('Bosque del campus'), findsOneWidget);
    expect(find.text('Fecha de creación'), findsOneWidget);
    expect(find.text('Última modificación'), findsOneWidget);
    expect(find.text('Observado bajo la hojarasca'), findsOneWidget);
    expect(find.text('Sin especificar'), findsNWidgets(2));
    expect(find.text('Latitud 4.61234\nLongitud -74.09876'), findsOneWidget);
    expect(find.text('Latitud 0.00000\nLongitud 0.00000'), findsOneWidget);
    expect(find.text('Sin coordenadas registradas'), findsOneWidget);
    expect(find.text('2518.6 msnm'), findsOneWidget);
    expect(find.text('0.0 msnm'), findsOneWidget);
    expect(find.text('Sin altura registrada'), findsOneWidget);
  });

  testWidgets(
    'opens only the selected record and wraps long fields at large scale',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final longDescription = List.filled(30, 'Observación de campo').join(' ');
      await tester.pumpWidget(
        MaterialApp(
          locale: Locale('es'),
          supportedLocales: [Locale('es')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(1.5)),
            child: child!,
          ),
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 390,
                child: SpeciesReportList(
                  reports: [
                    {
                      'bicho_ia': 'Canthon',
                      'id_reporte': 'first',
                      'nombre_comun': 'Escarabajo',
                      'descripcion': longDescription,
                    },
                    {'bicho_ia': 'Ontherus', 'id_reporte': 'second'},
                  ],
                  loadTaxonomy: (_) async => {'exito': false},
                  onEdit: (_) {},
                  onDelete: (_) {},
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.byType(Card), findsNWidgets(2));
      expect(find.byType(SpeciesReportView), findsNothing);
      await tester.tap(find.text('Canthon'));
      await tester.pumpAndSettle();
      expect(find.byType(SpeciesReportView), findsOneWidget);
      expect(find.text('Escarabajo'), findsOneWidget);
      expect(find.text(longDescription), findsOneWidget);
      expect(find.text('first'), findsOneWidget);
      expect(find.text('second'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('lightbox zooms in, zooms out and closes', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showReportPhoto(
                context,
                const AssetImage('assets/species_detail/species_beetle.png'),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    final viewer = tester.widget<InteractiveViewer>(
      find.byType(InteractiveViewer),
    );
    final transform = viewer.transformationController!;
    expect(transform.value.getMaxScaleOnAxis(), 1);
    await tester.tap(find.byTooltip('Zoom in'));
    await tester.pumpAndSettle();
    expect(transform.value.getMaxScaleOnAxis(), closeTo(1.5, .001));
    await tester.tap(find.byTooltip('Zoom out'));
    await tester.pumpAndSettle();
    expect(transform.value.getMaxScaleOnAxis(), 1);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsNothing);
  });
}
