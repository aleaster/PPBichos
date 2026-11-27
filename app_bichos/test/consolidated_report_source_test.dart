import 'package:app_bichos/consolidated_report_source.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'older server provides over 2,000 records through the last page',
    () async {
      final unitRecords = List.generate(
        2001,
        (index) => <String, dynamic>{
          '_id': index.toString().padLeft(24, '0'),
          'id_reporte': 'report-$index',
        },
      );
      final notebookRecord = <String, dynamic>{
        '_id': 'a' * 24,
        'id_reporte': 'notebook-report',
        'nombre_sitio': 'Bosque',
        'imagen_base64': 'photo',
      };
      final requests = <String>[];
      final source = ConsolidatedReportSource((
        path, {
        query,
        Duration? timeout,
      }) async {
        requests.add(path);
        return switch (path) {
          'reportes/consolidado' => throw const ReportHttpException(405),
          'reportes/unitarios' => {'data': unitRecords},
          'bitacoras' => {
            'data': [
              {'id_bitacora': 'notebook/1'},
            ],
          },
          'reportes/bitacora/notebook%2F1' => {
            'data': [notebookRecord],
          },
          _ => throw StateError(path),
        };
      });

      final reports = <String>{};
      String? cursor;
      do {
        final page = await source.load(
          query: '',
          type: 'todos',
          limit: 10,
          cursor: cursor,
        );
        expect(page.total, 2002);
        reports.addAll(
          page.records.map((record) => record['id_reporte'] as String),
        );
        cursor = page.nextCursor;
      } while (cursor != null);
      expect(reports, hasLength(2002));
      final all = await source.loadAll(query: '', type: 'todos');
      expect(
        all.map((record) => record['id_reporte']),
        unorderedEquals(reports),
      );

      final filtered = await source.load(
        query: 'BOSQUE',
        type: 'bitacora',
        limit: 10,
      );
      expect(filtered.records.single['id_bitacora'], 'notebook/1');
      expect(
        (await source.detail(filtered.records.single))['imagen_base64'],
        'photo',
      );
      expect(requests, hasLength(4));
    },
  );

  test('current server uses the native cursor and detail routes', () async {
    final source = ConsolidatedReportSource((
      path, {
      query,
      Duration? timeout,
    }) async {
      if (path == 'reportes/consolidado') {
        expect(query?['cursor'], 'opaque');
        return {
          'data': [
            {'id_reporte': 'report/1'},
          ],
          'next_cursor': 'next',
        };
      }
      expect(path, 'reportes/consolidado/report%2F1');
      return {
        'data': {'id_reporte': 'report/1', 'imagen_base64': 'photo'},
      };
    });
    final page = await source.load(
      query: '',
      type: 'todos',
      limit: 10,
      cursor: 'opaque',
    );
    expect(page.nextCursor, 'next');
    expect(
      (await source.detail(page.records.single))['imagen_base64'],
      'photo',
    );
  });

  test(
    'loading all records follows the native cursors to completion',
    () async {
      final cursors = <String?>[];
      final source = ConsolidatedReportSource((
        path, {
        query,
        Duration? timeout,
      }) async {
        expect(path, 'reportes/consolidado');
        expect(query?['limite'], '50');
        expect(query?['tipo'], 'bitacora');
        final cursor = query?['cursor'];
        cursors.add(cursor);
        return {
          'data': [
            {'id_reporte': cursors.length},
          ],
          'next_cursor': cursors.length < 3 ? '${cursors.length}' : null,
        };
      });
      final all = await source.loadAll(query: '', type: 'bitacora');
      expect(cursors, [null, '1', '2']);
      expect(all.map((record) => record['id_reporte']), [1, 2, 3]);
    },
  );
  test(
    'a consolidated route without cursors falls back to all records',
    () async {
      final records = List.generate(
        51,
        (index) => <String, dynamic>{'id_reporte': 'report-$index'},
      );
      final source = ConsolidatedReportSource(
        (path, {query, Duration? timeout}) async => switch (path) {
          'reportes/consolidado' => {'data': records.take(50).toList()},
          'reportes/unitarios' => {'data': records},
          'bitacoras' => {'data': []},
          _ => throw StateError(path),
        },
      );
      final all = await source.loadAll(query: '', type: 'todos');
      expect(all, hasLength(51));
      expect(all, unorderedEquals(records));
    },
  );
}
