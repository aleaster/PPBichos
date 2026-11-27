import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'preferences.dart';
import 'report_photo.dart';

const _forest = Color(0xFF0C2D15);
const _green = Color(0xFF197E31);
const _border = Color(0xFFA5D4BD);

class SpeciesReportList extends StatelessWidget {
  const SpeciesReportList({
    super.key,
    required this.reports,
    required this.loadTaxonomy,
    required this.onEdit,
    required this.onDelete,
  });

  final List<dynamic> reports;
  final Future<Map<String, dynamic>> Function(String) loadTaxonomy;
  final ValueChanged<Map<String, dynamic>> onEdit;
  final ValueChanged<String> onDelete;

  @override
  Widget build(BuildContext context) => ListView.separated(
    padding: const EdgeInsets.all(12),
    itemCount: reports.length,
    separatorBuilder: (_, _) => const SizedBox(height: 8),
    itemBuilder: (context, index) {
      final report = Map<String, dynamic>.from(reports[index] as Map);
      final created = formatReportDate(context, report['fecha_creacion']);
      final modified = formatReportDate(context, report['fecha_modificacion']);
      final site = report['nombre_sitio']?.toString().trim();
      return Card(
        child: ListTile(
          leading: const Icon(Icons.bug_report_outlined),
          title: Text(
            reportTitle(context, report),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Text(
            [
              site?.isNotEmpty == true
                  ? site!
                  : context.tr('Sin especificar', 'Unspecified'),
              if (created != null)
                "${context.tr('Creado', 'Created')} · $created",
              if (modified != null)
                "${context.tr('Modificado', 'Modified')} · $modified",
            ].join('\n'),
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () {
            final species = report['bicho_ia']?.toString();
            final taxonomy = hasKnownSpecies(species)
                ? loadTaxonomy(species!)
                : null;
            Navigator.of(context).push<void>(
              MaterialPageRoute(
                builder: (detailContext) => ReportDetailScreen(
                  report: report,
                  taxonomy: taxonomy,
                  onEdit: () {
                    Navigator.pop(detailContext);
                    onEdit(report);
                  },
                  onDelete: () {
                    Navigator.pop(detailContext);
                    onDelete(report['id_reporte'].toString());
                  },
                ),
              ),
            );
          },
        ),
      );
    },
  );
}

bool hasKnownSpecies(String? species) =>
    species != null &&
    !const [
      '',
      'desconocido',
      'analizando...',
      'no identificado',
    ].contains(species.trim().toLowerCase());

String? formatReportDate(BuildContext context, Object? value) {
  final date = DateTime.tryParse(value?.toString() ?? '')?.toLocal();
  if (date == null) return null;
  final locale = MaterialLocalizations.of(context);
  final time = locale.formatTimeOfDay(
    TimeOfDay.fromDateTime(date),
    alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
  );
  return '${locale.formatShortDate(date)} $time';
}

String reportTitle(BuildContext context, Map<String, dynamic> report) {
  final species = report['bicho_ia']?.toString().trim();
  if (hasKnownSpecies(species)) return species!;
  if (species?.toLowerCase() == 'analizando...') {
    return context.tr('Analizando…', 'Analyzing…');
  }
  return context.tr('Sin identificar', 'Unidentified');
}

class ReportDetailScreen extends StatelessWidget {
  const ReportDetailScreen({
    super.key,
    required this.report,
    this.taxonomy,
    this.localPhoto,
    this.localTitle,
    this.localStatus,
    this.onEdit,
    this.onDelete,
  });

  final Map<String, dynamic> report;
  final Future<Map<String, dynamic>>? taxonomy;
  final ImageProvider? localPhoto;
  final String? localTitle;
  final String? localStatus;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.tr('Registro completo', 'Full record'))),
    body: SingleChildScrollView(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: SpeciesReportView(
            report: report,
            taxonomy: taxonomy,
            onEdit: onEdit,
            onDelete: onDelete,
            localPhoto: localPhoto,
            localTitle: localTitle,
            localStatus: localStatus,
          ),
        ),
      ),
    ),
  );
}

class SpeciesReportView extends StatelessWidget {
  const SpeciesReportView({
    super.key,
    required this.report,
    this.onEdit,
    this.onDelete,
    this.onBack,
    this.localPhoto,
    this.localTitle,
    this.localStatus,
    this.topInset = 0,
    this.taxonomy,
  });

  final Map<String, dynamic> report;
  final Future<Map<String, dynamic>>? taxonomy;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final ImageProvider? localPhoto;
  final String? localTitle;
  final String? localStatus;
  final VoidCallback? onBack;
  final double topInset;

  double? _coordinate(String field, String alias, double limit) {
    for (final value in [report[field], report[alias]]) {
      final number = double.tryParse(value?.toString() ?? '');
      if (number != null && number.isFinite && number.abs() <= limit) {
        return number;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final scale = (constraints.maxWidth / 390).clamp(.8, 1.35);
        final latitude = _coordinate('latitud', 'lat', 90);
        final longitude = _coordinate('longitud', 'lon', 180);
        final altitude = _coordinate('altitud', 'altura', double.infinity);
        final coordinates = latitude != null && longitude != null
            ? '${context.tr('Latitud', 'Latitude')} ${latitude.toStringAsFixed(5)}\n'
                  '${context.tr('Longitud', 'Longitude')} ${longitude.toStringAsFixed(5)}'
            : null;
        final photo = localPhoto ?? reportPhoto(report['imagen_base64']);
        Widget hero = const ColoredBox(color: _forest);
        if (photo != null) {
          hero = Image(
            image: photo,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => const ColoredBox(color: _forest),
          );
          hero = Semantics(
            image: true,
            label: context.tr(
              'Abrir fotografía del reporte',
              'Open report photo',
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => showReportPhoto(
                  context,
                  photo,
                  requiresSession: localPhoto == null,
                ),
                child: hero,
              ),
            ),
          );
        }
        final buttonSize = 36 * scale;
        final heroHeight = photo != null
            ? (210 * scale).clamp(
                topInset + buttonSize + 22 * scale,
                double.infinity,
              )
            : topInset + buttonSize + 34 * scale;
        return ColoredBox(
          color: Theme.of(context).colorScheme.surface,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: heroHeight,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    hero,
                    if (topInset > 0)
                      Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        height: topInset,
                        child: const AnnotatedRegion<SystemUiOverlayStyle>(
                          value: SystemUiOverlayStyle.light,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [Color(0x55000000), Colors.transparent],
                              ),
                            ),
                          ),
                        ),
                      ),
                    Positioned(
                      bottom: 0,
                      left: 0,
                      right: 0,
                      height: 30 * scale,
                      child: CustomPaint(
                        painter: _PhotoWave(
                          Theme.of(context).colorScheme.surface,
                        ),
                      ),
                    ),
                    Positioned(
                      bottom: 9 * scale,
                      right: 0,
                      width: 48 * scale,
                      child: const _Artwork('hero_leaves'),
                    ),
                    Positioned(
                      top: (40 * scale).clamp(topInset + 2, double.infinity),
                      left: 7 * scale,
                      right: 5 * scale,
                      child: Row(
                        children: [
                          if (onBack != null)
                            _HeroButton(
                              label: MaterialLocalizations.of(
                                context,
                              ).backButtonTooltip,
                              icon: Icons.arrow_back_rounded,
                              onPressed: onBack!,
                              scale: scale,
                            ),
                          const Spacer(),
                          if (onEdit != null)
                            _HeroButton(
                              label: context.tr(
                                'Editar hallazgo',
                                'Edit finding',
                              ),
                              icon: Icons.edit_outlined,
                              onPressed: onEdit!,
                              scale: scale,
                            ),
                          if (onDelete != null)
                            _HeroButton(
                              label: context.tr(
                                'Eliminar hallazgo',
                                'Delete finding',
                              ),
                              icon: Icons.delete_outline_rounded,
                              onPressed: onDelete!,
                              scale: scale,
                              color: const Color(0xFFE63730),
                              background: const Color(0xFFFFF6F5),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(21 * scale, 0, 18 * scale, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Identification(
                      name: localTitle ?? reportTitle(context, report),
                      badge:
                          localStatus ??
                          context.tr(
                            'Identificación por IA',
                            'AI identification',
                          ),
                      badgeIcon: localStatus == null
                          ? Icons.auto_awesome
                          : Icons.cloud_outlined,
                      scale: scale,
                    ),
                    SizedBox(height: 5 * scale),
                    _RecordRow(
                      icon: Icons.label_outline,
                      label: context.tr('Nombre común', 'Common name'),
                      value: report['nombre_comun'],
                      scale: scale,
                    ),
                    if (formatReportDate(context, report['fecha_creacion'])
                        case final String date)
                      _RecordRow(
                        icon: Icons.calendar_today_outlined,
                        label: context.tr('Fecha de creación', 'Created on'),
                        value: date,
                        scale: scale,
                      ),
                    if (formatReportDate(context, report['fecha_modificacion'])
                        case final String date)
                      _RecordRow(
                        icon: Icons.edit_calendar_outlined,
                        label: context.tr(
                          'Última modificación',
                          'Last modified',
                        ),
                        value: date,
                        scale: scale,
                      ),
                    _RecordRow(
                      icon: Icons.place_rounded,
                      label: context.tr('Sitio', 'Site'),
                      value: report['nombre_sitio'],
                      emptyLabel: context.tr('Sin especificar', 'Unspecified'),
                      scale: scale,
                    ),
                    _RecordRow(
                      icon: Icons.description_outlined,
                      label: context.tr('Descripción', 'Description'),
                      value: report['descripcion'],
                      scale: scale,
                    ),
                    _RecordRow(
                      icon: Icons.my_location_rounded,
                      label: context.tr('Ubicación', 'Location'),
                      value: coordinates,
                      emptyLabel: context.tr(
                        'Sin coordenadas registradas',
                        'No coordinates recorded',
                      ),
                      scale: scale,
                    ),
                    _RecordRow(
                      icon: Icons.cloud_outlined,
                      label: context.tr('Clima', 'Weather'),
                      value: report['clima'],
                      scale: scale,
                    ),

                    _RecordRow(
                      icon: Icons.terrain,
                      label: context.tr('Altura', 'Elevation'),
                      value: altitude != null
                          ? '${altitude.toStringAsFixed(1)} msnm'
                          : null,
                      emptyLabel: context.tr(
                        'Sin altura registrada',
                        'No elevation recorded',
                      ),
                      scale: scale,
                    ),
                    for (final (key, label, icon) in [
                      (
                        'id_reporte',
                        context.tr('ID del registro', 'Record ID'),
                        Icons.tag,
                      ),
                      (
                        'id_bitacora',
                        context.tr('ID de bitácora', 'Notebook ID'),
                        Icons.book_outlined,
                      ),
                    ])
                      if (report.containsKey(key))
                        _RecordRow(
                          icon: icon,
                          label: label,
                          value: report[key],
                          scale: scale,
                        ),
                  ],
                ),
              ),
              if (taxonomy != null)
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    12 * scale,
                    11 * scale,
                    10 * scale,
                    0,
                  ),
                  child: FutureBuilder<Map<String, dynamic>>(
                    future: taxonomy,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      final data = snapshot.data;
                      if (snapshot.hasError ||
                          data == null ||
                          data['exito'] == false) {
                        return Text(
                          context.tr(
                            'Ficha taxonómica no disponible en la base de conocimiento.',
                            'Taxonomy is unavailable in the knowledge base.',
                          ),
                          style: const TextStyle(color: Colors.grey),
                        );
                      }
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _TaxonomyCard(data: data, scale: scale),
                          SizedBox(height: 13 * scale),
                          _EcologyCard(data: data, scale: scale),
                        ],
                      );
                    },
                  ),
                ),
              SizedBox(height: 21 * scale),
            ],
          ),
        );
      },
    );
  }
}

class _Identification extends StatelessWidget {
  const _Identification({
    required this.name,
    required this.badge,
    required this.badgeIcon,
    required this.scale,
  });

  final String name;
  final String badge;
  final IconData badgeIcon;
  final double scale;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: Stack(
        alignment: Alignment.bottomLeft,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(11 * scale),
                  gradient: const LinearGradient(
                    colors: [Color(0xFF27863D), Color(0xFF2D9447)],
                  ),
                ),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: 8 * scale,
                    vertical: 4 * scale,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(badgeIcon, color: Colors.white, size: 15 * scale),
                      SizedBox(width: 6 * scale),
                      Flexible(
                        child: Text(
                          badge,
                          style: TextStyle(
                            fontSize: 12 * scale,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(height: scale),
              Padding(
                padding: EdgeInsets.only(right: 65 * scale),
                child: Text(
                  name,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontSize: 29 * scale,
                    letterSpacing: 0.25 * scale,
                    fontWeight: FontWeight.w900,
                    fontStyle: FontStyle.italic,
                    height: 1.13,
                  ),
                ),
              ),
              SizedBox(height: 6 * scale),
              Container(
                width: 52 * scale,
                height: 3 * scale,
                decoration: BoxDecoration(
                  color: _green,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ],
          ),
          Positioned(
            bottom: 3 * scale,
            right: 0,
            child: Row(
              children: [
                Container(
                  width: 0.75 * scale,
                  height: 32 * scale,
                  color: const Color(0xFFB9BCBF),
                ),
                SizedBox(width: 16 * scale),
                _Artwork('species_beetle', width: 48 * scale),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RecordRow extends StatelessWidget {
  const _RecordRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.scale,
    this.emptyLabel,
  });

  final IconData icon;
  final String label;
  final Object? value;
  final String? emptyLabel;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final text = value?.toString() ?? '';
    final missing = text.trim().isEmpty;
    return DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(
          bottom: BorderSide(color: Color(0xFFDADDE0), width: 0.7),
        ),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: 5 * scale,
          vertical: 6 * scale,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: _green, size: 18 * scale),
            SizedBox(width: 10 * scale),
            Flexible(
              child: Text(
                label,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                  fontSize: 13 * scale,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            SizedBox(width: 13 * scale),
            Expanded(
              flex: 2,
              child: Text(
                missing
                    ? emptyLabel ?? context.tr('Sin registrar', 'Not recorded')
                    : text,
                style: TextStyle(
                  color: missing
                      ? Theme.of(context).colorScheme.onSurfaceVariant
                      : Theme.of(context).colorScheme.onSurface,
                  fontSize: 13 * scale,
                  fontStyle: missing ? FontStyle.italic : FontStyle.normal,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroButton extends StatelessWidget {
  const _HeroButton({
    required this.label,
    required this.icon,
    required this.onPressed,
    required this.scale,
    this.color = _green,
    this.background = const Color(0xFFF8FCF7),
  });

  final String label;
  final IconData icon;
  final VoidCallback onPressed;
  final double scale;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(13 * scale),
    );
    final size = 35 * scale;
    return Stack(
      alignment: Alignment.center,
      children: [
        Material(
          elevation: 4,
          shadowColor: const Color(0x44000000),
          shape: shape,
          color: background,
          child: SizedBox.square(dimension: size),
        ),
        IconButton(
          tooltip: label,
          onPressed: onPressed,
          icon: Icon(icon),
          style: IconButton.styleFrom(
            foregroundColor: color,
            iconSize: 19 * scale,
            fixedSize: Size.square(size),
            minimumSize: Size.zero,
            padding: EdgeInsets.zero,
            shape: shape,
            tapTargetSize: MaterialTapTargetSize.padded,
            visualDensity: VisualDensity.standard,
          ),
        ),
      ],
    );
  }
}

class _Artwork extends StatelessWidget {
  const _Artwork(this.name, {this.width});

  final String name;
  final double? width;

  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/species_detail/$name.png',
    width: width,
    fit: BoxFit.contain,
    excludeFromSemantics: true,
  );
}

class _PhotoWave extends CustomPainter {
  const _PhotoWave(this.surface);

  final Color surface;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 390, size.height / 35);
    final green = Path()
      ..moveTo(0, 24)
      ..cubicTo(65, -12, 137, 15, 213, 20)
      ..cubicTo(277, 25, 330, 10, 390, 0)
      ..lineTo(390, 35)
      ..lineTo(0, 35)
      ..close();
    canvas.drawPath(
      green,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFA6CD63), Color(0xFF3C784A), Color(0xFF397946)],
          stops: [0, 0.14, 1],
        ).createShader(const Rect.fromLTWH(0, 0, 390, 35)),
    );
    final white = Path()
      ..moveTo(0, 35)
      ..cubicTo(5, 3, 107, 17, 180, 21)
      ..cubicTo(246, 26, 270, 32, 311, 27)
      ..cubicTo(352, 23, 379, 10, 390, 34)
      ..lineTo(390, 35)
      ..close();
    canvas.drawPath(white, Paint()..color = surface);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PhotoWave oldDelegate) => surface != oldDelegate.surface;
}

class _TaxonomyCard extends StatelessWidget {
  const _TaxonomyCard({required this.data, required this.scale});

  static const levels = <(String, String, String)>[
    ('Reino', 'Kingdom', 'reino'),
    ('Filo', 'Phylum', 'filo'),
    ('Clase', 'Class', 'clase'),
    ('Orden', 'Order', 'orden'),
    ('Familia', 'Family', 'familia'),
    ('Género', 'Genus', 'genero'),
    ('Especie', 'Species', 'especie'),
  ];

  final Map<String, dynamic> data;
  final double scale;

  @override
  Widget build(BuildContext context) {
    return _SectionCard(
      scale: scale,
      title: context.tr('Ficha Taxonómica', 'Taxonomy'),
      icon: 'taxonomy_layers',
      leaves: 'taxonomy_leaves',
      gradient: const LinearGradient(
        colors: [Color(0xFFC5E6BF), Color(0xFFF1FAEC), Color(0xFFB6DBB1)],
        stops: [0, 0.36, 1],
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          15 * scale,
          4 * scale,
          8 * scale,
          6 * scale,
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final artworkWidth = constraints.maxWidth * 0.35;
            return Stack(
              alignment: Alignment.centerRight,
              children: [
                Positioned(
                  top: 5 * scale,
                  bottom: 5 * scale,
                  right: artworkWidth,
                  width: 0.7 * scale,
                  child: const ColoredBox(color: Color(0xFFA7BEB0)),
                ),
                Padding(
                  padding: EdgeInsets.only(right: artworkWidth + 7 * scale),
                  child: Column(
                    children: [
                      for (final (es, en, key) in levels)
                        Padding(
                          padding: EdgeInsets.symmetric(vertical: 1.35 * scale),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                flex: 5,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(
                                      9 * scale,
                                    ),
                                    gradient: const LinearGradient(
                                      colors: [
                                        Color(0xFFDBEFDB),
                                        Color(0xFFD6EBD5),
                                      ],
                                    ),
                                  ),
                                  child: Padding(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 8 * scale,
                                      vertical: 1.15 * scale,
                                    ),
                                    child: Text(
                                      context.tr(es, en),
                                      style: TextStyle(
                                        color: _forest,
                                        fontSize: 11.5 * scale,
                                        fontWeight: FontWeight.w800,
                                        height: 1.18,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              SizedBox(width: 12 * scale),
                              Expanded(
                                flex: 6,
                                child: Text(
                                  data[key]?.toString() ??
                                      context.tr(
                                        'Sin registrar',
                                        'Not recorded',
                                      ),
                                  style: TextStyle(
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.onSurface,
                                    fontSize: 12 * scale,
                                    height: 1.28,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                Positioned(
                  right: 0,
                  bottom: 0,
                  top: 5 * scale,
                  width: artworkWidth - 4 * scale,
                  child: const Align(
                    alignment: Alignment.bottomCenter,
                    child: _Artwork('taxonomy_beetle'),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _EcologyCard extends StatelessWidget {
  const _EcologyCard({required this.data, required this.scale});

  static const fields = <(String, String, String, String)>[
    ('Nombre Común', 'Common name', 'nombre_comun', 'ecology_tag'),
    ('Importancia', 'Importance', 'importancia', 'ecology_seedling'),
    ('Indicador de Suelo', 'Soil indicator', 'indicador', 'ecology_soil'),
    ('Observación', 'Observation', 'observacion', 'ecology_search'),
  ];

  final Map<String, dynamic> data;
  final double scale;

  @override
  Widget build(BuildContext context) {
    return _SectionCard(
      scale: scale,
      title: context.tr('Información Ecológica', 'Ecology'),
      icon: 'ecology_leaf',
      leaves: 'ecology_leaves',
      dark: true,
      gradient: const LinearGradient(
        colors: [Color(0xFF216642), Color(0xFF2B8350)],
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          10 * scale,
          6 * scale,
          7 * scale,
          8 * scale,
        ),
        child: Column(
          children: [
            for (final (index, (es, en, key, icon)) in fields.indexed) ...[
              if (index > 0) SizedBox(height: 6 * scale),
              DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12 * scale),
                  gradient: const LinearGradient(
                    colors: [Color(0xFFF9FCF7), Color(0xFFF1F6F0)],
                  ),
                ),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    0,
                    (index == 0 ? 2 : 4) * scale,
                    5 * scale,
                    (index == 0 ? 3 : 5) * scale,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10 * scale),
                        child: _Artwork(icon, width: 35 * scale),
                      ),
                      SizedBox(width: 9 * scale),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.tr(es, en),
                              style: TextStyle(
                                color: _forest,
                                fontWeight: FontWeight.w800,
                                fontSize: 13 * scale,
                                height: 1.12,
                              ),
                            ),
                            SizedBox(height: 2 * scale),
                            Text(
                              data[key]?.toString() ??
                                  context.tr('Sin registrar', 'Not recorded'),
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.onSurface,
                                fontSize: 12 * scale,
                                height: 1.19,
                                fontStyle: index == 0
                                    ? FontStyle.normal
                                    : FontStyle.italic,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.scale,
    required this.title,
    required this.icon,
    required this.leaves,
    required this.gradient,
    required this.child,
    this.dark = false,
  });

  final double scale;
  final String title;
  final String icon;
  final String leaves;
  final Gradient gradient;
  final Widget child;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(15 * scale);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: const [
          BoxShadow(
            color: Color(0x1B182D21),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: radius,
          border: Border.all(color: _border),
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: Theme.of(context).brightness == Brightness.light
                ? gradient
                : null,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Stack(
                alignment: Alignment.centerRight,
                children: [
                  Positioned(
                    top: 0,
                    right: 0,
                    bottom: 0,
                    width: (dark ? 63 : 50) * scale,
                    child: Align(
                      alignment: Alignment.topRight,
                      child: _Artwork(leaves),
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      9 * scale,
                      1 * scale,
                      32 * scale,
                      1 * scale,
                    ),
                    child: Row(
                      children: [
                        ClipOval(child: _Artwork(icon, width: 31 * scale)),
                        SizedBox(width: 10 * scale),
                        Expanded(
                          child: Text(
                            title,
                            style: TextStyle(
                              color:
                                  Theme.of(context).brightness ==
                                      Brightness.dark
                                  ? Theme.of(context).colorScheme.onSurface
                                  : dark
                                  ? Colors.white
                                  : _forest,
                              fontSize: 15.5 * scale,
                              fontWeight: FontWeight.w800,
                              height: 1.12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: dark
                      ? BorderRadius.vertical(top: Radius.circular(14 * scale))
                      : null,
                ),
                child: child,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
