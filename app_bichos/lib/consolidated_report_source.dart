typedef ReportFields = Map<String, dynamic>;
typedef ReportPage = ({
  List<ReportFields> records,
  String? nextCursor,
  int? total,
});
typedef ReportRequest =
    Future<ReportFields> Function(
      String path, {
      Map<String, String>? query,
      Duration timeout,
    });

class ReportHttpException implements Exception {
  const ReportHttpException(this.statusCode);

  final int statusCode;
}

class ConsolidatedReportSource {
  ConsolidatedReportSource(this._get);

  final ReportRequest _get;
  List<ReportFields>? _legacyRecords;
  Future<List<ReportFields>>? _legacyLoad;

  Future<List<ReportFields>> loadAll({
    required String query,
    required String type,
  }) async {
    const limit = 50;
    var page = await load(query: query, type: type);
    final records = [...page.records];
    final cursors = <String>{};
    for (
      var cursor = page.nextCursor;
      cursor != null;
      cursor = page.nextCursor
    ) {
      if (!cursors.add(cursor)) throw StateError('Repeated report cursor');
      page = await load(query: query, type: type, limit: limit, cursor: cursor);
      records.addAll(page.records);
    }
    return records;
  }

  Future<ReportPage> load({
    required String query,
    required String type,
    int? limit,
    String? cursor,
  }) async {
    if (_legacyRecords == null && _legacyLoad == null) {
      try {
        final response = await _get(
          'reportes/consolidado',
          query: {
            'q': query,
            'tipo': type,
            'limite': '${limit ?? 50}',
            'cursor': ?cursor,
          },
        );
        if (response.containsKey('next_cursor')) {
          return (
            records: _records(response),
            nextCursor: response['next_cursor'] as String?,
            total: null,
          );
        }
        if (cursor != null) throw StateError('Missing report cursor');
      } on ReportHttpException catch (error) {
        if (cursor != null ||
            (error.statusCode != 404 && error.statusCode != 405)) {
          rethrow;
        }
      }
    }

    final load = _legacyLoad ??= _legacyRecords == null
        ? loadServerRecords()
        : null;
    if (load != null) {
      try {
        _legacyRecords = await load;
      } finally {
        if (identical(_legacyLoad, load)) _legacyLoad = null;
      }
    }
    final needle = query.toLowerCase();
    final filtered = _legacyRecords!.where((record) {
      final hasNotebook = (record['id_bitacora']?.toString() ?? '').isNotEmpty;
      if (type == 'unitario' && hasNotebook) return false;
      if (type == 'bitacora' && !hasNotebook) return false;
      return needle.isEmpty ||
          const [
            'id_reporte',
            'id_bitacora',
            'bicho_ia',
            'nombre_comun',
            'nombre_sitio',
            'descripcion',
          ].any(
            (field) => (record[field]?.toString() ?? '').toLowerCase().contains(
              needle,
            ),
          );
    }).toList();
    final start = cursor == null ? 0 : int.parse(cursor);
    final records = filtered
        .skip(start)
        .take(limit ?? filtered.length)
        .toList();
    final end = start + records.length;
    return (
      records: records,
      nextCursor: end < filtered.length ? '$end' : null,
      total: filtered.length,
    );
  }

  Future<ReportFields> detail(ReportFields summary) async {
    if (_legacyRecords != null) return summary;
    final id = Uri.encodeComponent(summary['id_reporte'].toString());
    final response = await _get('reportes/consolidado/$id');
    return response['data'] as ReportFields;
  }

  Future<List<ReportFields>> loadServerRecords() async {
    const timeout = Duration(minutes: 2);
    final responses = await Future.wait([
      _get('reportes/unitarios', timeout: timeout),
      _get('bitacoras', timeout: timeout),
    ]);
    final records = _records(responses[0]).toList();
    final notebooks = _records(responses[1])
        .map((notebook) => notebook['id_bitacora'])
        .whereType<String>()
        .where((id) => id.isNotEmpty)
        .toSet()
        .toList();
    const batchSize = 4;
    for (var index = 0; index < notebooks.length; index += batchSize) {
      final batch = await Future.wait(
        notebooks.skip(index).take(batchSize).map((id) async {
          final response = await _get(
            'reportes/bitacora/${Uri.encodeComponent(id)}',
            timeout: timeout,
          );
          return _records(
            response,
          ).map((record) => {...record, 'id_bitacora': id});
        }),
      );
      records.addAll(batch.expand((group) => group));
    }
    records.sort(
      (a, b) =>
          (b['_id']?.toString() ?? '').compareTo(a['_id']?.toString() ?? ''),
    );
    return records;
  }

  static List<ReportFields> _records(ReportFields response) =>
      (response['data'] as List<dynamic>).cast<ReportFields>();
}
