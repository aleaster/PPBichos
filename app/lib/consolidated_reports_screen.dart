import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'api_config.dart';
import 'consolidated_report_source.dart';
import 'preferences.dart';
import 'species_report_view.dart';
import 'ui_components.dart';

class ConsolidatedReportsScreen extends StatelessWidget {
  const ConsolidatedReportsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = FirebaseAuth.instance;
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('Registro consolidado', 'Consolidated records')),
      ),
      body: StreamBuilder<User?>(
        stream: auth.authStateChanges(),
        initialData: auth.currentUser,
        builder: (context, snapshot) {
          final user = snapshot.data;
          return user != null
              ? _ReportTable(key: ValueKey(user.uid), user: user)
              : ScreenMessage(
                  icon: Icons.lock_outline,
                  title: context.tr('Inicia sesión', 'Sign in'),
                  message: context.tr(
                    'Consulta los registros de tu cuenta.',
                    'View records in your account.',
                  ),
                );
        },
      ),
    );
  }
}

Future<ReportFields> _get(
  User user,
  String path, {
  Map<String, String>? query,
  Duration timeout = const Duration(seconds: 20),
}) async {
  final token = await user.getIdToken();
  if (token == null || FirebaseAuth.instance.currentUser?.uid != user.uid) {
    throw StateError('Session changed');
  }
  final response = await http
      .get(
        Uri.parse('$apiBaseUrl/$path').replace(queryParameters: query),
        headers: {'Authorization': 'Bearer $token'},
      )
      .timeout(timeout);
  if (FirebaseAuth.instance.currentUser?.uid != user.uid) {
    throw StateError('Session changed');
  }
  if (response.statusCode != 200) {
    throw ReportHttpException(response.statusCode);
  }
  return jsonDecode(utf8.decode(response.bodyBytes)) as ReportFields;
}

class _ReportTable extends StatefulWidget {
  const _ReportTable({super.key, required this.user});

  final User user;

  @override
  State<_ReportTable> createState() => _ReportTableState();
}

class _ReportTableState extends State<_ReportTable> {
  final _query = TextEditingController();
  String _type = 'todos';
  String _appliedQuery = '';
  late final _source = ConsolidatedReportSource(
    (path, {query, timeout = const Duration(seconds: 20)}) =>
        _get(widget.user, path, query: query, timeout: timeout),
  );
  late Future<List<ReportFields>> _records;

  @override
  void initState() {
    super.initState();
    _records = _load();
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<List<ReportFields>> _load() =>
      _source.loadAll(query: _appliedQuery, type: _type);

  void _search() => setState(() {
    _appliedQuery = _query.text.trim();
    _records = _load();
  });

  @override
  Widget build(BuildContext context) {
    final tr = context.tr;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            TextField(
              controller: _query,
              maxLength: 120,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _search(),
              decoration: InputDecoration(
                labelText: tr('Buscar registros', 'Search records'),
                suffixIcon: IconButton(
                  tooltip: tr('Buscar', 'Search'),
                  onPressed: _search,
                  icon: const Icon(Icons.search),
                ),
              ),
            ),
            DropdownButton<String>(
              value: _type,
              isExpanded: true,
              items: [
                DropdownMenuItem(
                  value: 'todos',
                  child: Text(tr('Todos los registros', 'All records')),
                ),
                DropdownMenuItem(
                  value: 'unitario',
                  child: Text(tr('Sin bitácora', 'Without notebook')),
                ),
                DropdownMenuItem(
                  value: 'bitacora',
                  child: Text(tr('Con bitácora', 'With notebook')),
                ),
              ],
              onChanged: (value) {
                if (value == null) return;
                _type = value;
                _search();
              },
            ),
            Expanded(
              child: FutureBuilder<List<ReportFields>>(
                future: _records,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return ScreenMessage(
                      icon: Icons.error_outline,
                      title: tr('No se pudo cargar', 'Unable to load'),
                      message: tr(
                        'Revisa tu conexión e inténtalo de nuevo.',
                        'Check your connection and try again.',
                      ),
                      action: tr('Reintentar', 'Retry'),
                      onAction: () => setState(() {
                        _records = _load();
                      }),
                    );
                  }
                  final records = snapshot.data!;
                  if (records.isEmpty) {
                    return Center(
                      child: Text(
                        tr(
                          'No hay registros para estos filtros.',
                          'No records match these filters.',
                        ),
                      ),
                    );
                  }
                  return _ConsolidatedTable(
                    records: records,
                    onOpen: (report) => Navigator.push<void>(
                      context,
                      MaterialPageRoute(
                        builder: (_) => _ConsolidatedDetail(
                          user: widget.user,
                          load: () => _source.detail(report),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ConsolidatedTable extends StatefulWidget {
  const _ConsolidatedTable({required this.records, required this.onOpen});

  final List<ReportFields> records;
  final ValueChanged<ReportFields> onOpen;

  @override
  State<_ConsolidatedTable> createState() => _ConsolidatedTableState();
}

class _ConsolidatedTableState extends State<_ConsolidatedTable> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Widget _cell(double width, Widget child) => SizedBox(
    width: width,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: child,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final tr = context.tr;
    final columns = <(String, String, double)>[
      ('fecha_creacion', tr('Fecha de creación', 'Created on'), 175),
      ('fecha_modificacion', tr('Última modificación', 'Last modified'), 175),
      ('nombre_comun', tr('Nombre común', 'Common name'), 155),
      ('nombre_sitio', tr('Sitio', 'Site'), 180),
      ('descripcion', tr('Descripción', 'Description'), 240),
      ('clima', tr('Clima', 'Weather'), 130),
      ('latitud', tr('Latitud', 'Latitude'), 120),
      ('longitud', tr('Longitud', 'Longitude'), 120),
      ('altura', tr('Altura', 'Elevation'), 110),
      ('id_bitacora', tr('Bitácora', 'Notebook'), 200),
      ('id_reporte', tr('ID del registro', 'Record ID'), 240),
    ];
    const identificationWidth = 180.0;
    final tableWidth = columns.fold(
      identificationWidth,
      (width, column) => width + column.$3,
    );
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('${widget.records.length} ${tr('registros', 'records')}'),
        Expanded(
          child: Scrollbar(
            controller: _scroll,
            thumbVisibility: true,
            interactive: true,
            notificationPredicate: (notification) =>
                notification.metrics.axis == Axis.vertical,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: tableWidth,
                child: Column(
                  children: [
                    ColoredBox(
                      color: colors.surfaceContainerHighest,
                      child: DefaultTextStyle.merge(
                        style: const TextStyle(fontWeight: FontWeight.bold),
                        child: Row(
                          children: [
                            _cell(
                              identificationWidth,
                              Text(tr('Identificación', 'Identification')),
                            ),
                            for (final (_, label, width) in columns)
                              _cell(width, Text(label)),
                          ],
                        ),
                      ),
                    ),
                    Expanded(
                      child: ListView.separated(
                        controller: _scroll,
                        itemCount: widget.records.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final report = widget.records[index];
                          return Row(
                            children: [
                              _cell(
                                identificationWidth,
                                TextButton(
                                  onPressed: () => widget.onOpen(report),
                                  child: Text(reportTitle(context, report)),
                                ),
                              ),
                              for (final (key, _, width) in columns)
                                _cell(
                                  width,
                                  Text(
                                    (key == 'fecha_creacion' ||
                                                key == 'fecha_modificacion'
                                            ? formatReportDate(
                                                context,
                                                report[key],
                                              )
                                            : report[key]?.toString()) ??
                                        '—',
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ConsolidatedDetail extends StatefulWidget {
  const _ConsolidatedDetail({required this.user, required this.load});

  final User user;
  final Future<ReportFields> Function() load;

  @override
  State<_ConsolidatedDetail> createState() => _ConsolidatedDetailState();
}

class _ConsolidatedDetailState extends State<_ConsolidatedDetail> {
  late final _record = widget.load();
  Future<ReportFields>? _taxonomy;

  @override
  Widget build(BuildContext context) => FutureBuilder<ReportFields>(
    future: _record,
    builder: (context, snapshot) {
      if (snapshot.hasData) {
        final report = snapshot.data!;
        final species = report['bicho_ia']?.toString();
        if (hasKnownSpecies(species)) {
          final name = species!.replaceAll(RegExp('[-_]'), ' ').trim();
          _taxonomy ??= _get(
            widget.user,
            'detalle-bicho/${Uri.encodeComponent(name)}',
          );
        }
        return ReportDetailScreen(report: report, taxonomy: _taxonomy);
      }
      return Scaffold(
        appBar: AppBar(
          title: Text(context.tr('Registro completo', 'Full record')),
        ),
        body: Center(
          child: snapshot.hasError
              ? Text(
                  context.tr(
                    'No se pudo cargar el registro.',
                    'Unable to load the record.',
                  ),
                )
              : const CircularProgressIndicator(),
        ),
      );
    },
  );
}
