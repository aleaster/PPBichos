import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../api_config.dart';
import '../registros_unitarios_screen.dart';
import '../preferences.dart';
import '../species_report_view.dart';
import '../ui_components.dart';
import 'offline_reports.dart';
import 'report_queue.dart';

class LocalReportsScreen extends StatefulWidget {
  const LocalReportsScreen({super.key, this.notebookId, this.title});

  final String? notebookId;
  final String? title;

  @override
  State<LocalReportsScreen> createState() => _LocalReportsScreenState();
}

class _LocalReportsScreenState extends State<LocalReportsScreen> {
  int _page = 0;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: offlineReports,
    builder: (context, _) {
      final entries = offlineReports.entries
          .where(
            (entry) =>
                !entry.isNotebook &&
                (widget.notebookId == null ||
                    entry.fields['id_bitacora'] == widget.notebookId),
          )
          .toList();
      final pageCount =
          (entries.length + reportListLimit - 1) ~/ reportListLimit;
      final page = pageCount == 0 ? 0 : _page.clamp(0, pageCount - 1);
      final visibleEntries = entries
          .skip(page * reportListLimit)
          .take(reportListLimit)
          .toList();
      return Scaffold(
        appBar: widget.notebookId == null
            ? null
            : AppBar(
                title: Text(
                  widget.title ?? context.tr('Mis registros', 'My records'),
                ),
              ),
        body: SafeArea(
          top: false,
          child: CustomScrollView(
            key: ValueKey(page),
            slivers: [
              if (widget.notebookId == null)
                SliverToBoxAdapter(
                  child: StreamBuilder<User?>(
                    stream: FirebaseAuth.instance.authStateChanges(),
                    initialData: FirebaseAuth.instance.currentUser,
                    builder: (context, snapshot) {
                      if (FirebaseAuth.instance.currentUser == null) {
                        return const SizedBox.shrink();
                      }
                      return Align(
                        child: TextButton.icon(
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const RegistrosUnitariosScreen(),
                            ),
                          ),
                          icon: const Icon(Icons.cloud_outlined),
                          label: Text(
                            context.tr(
                              'Ver registros del servidor',
                              'View server records',
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              if (entries.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: ScreenMessage(
                    icon: Icons.bug_report_outlined,
                    title: context.tr(
                      'Todavía no hay reportes locales',
                      'No local reports yet',
                    ),
                    message: context.tr(
                      'Puedes crear un hallazgo sin conexión desde el mapa.',
                      'Create a finding offline from the map.',
                    ),
                  ),
                )
              else ...[
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(16, 12, 16, 10),
                    child: Text(
                      context.tr(
                        'Guardados en este teléfono',
                        'Saved on this phone',
                      ),
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurface,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                if (pageCount > 1)
                  SliverToBoxAdapter(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        TextButton(
                          onPressed: page == 0
                              ? null
                              : () => setState(() => _page = page - 1),
                          child: Text(context.tr('Anterior', 'Previous')),
                        ),
                        Text('${page + 1} / $pageCount'),
                        TextButton(
                          onPressed: page + 1 >= pageCount
                              ? null
                              : () => setState(() => _page = page + 1),
                          child: Text(context.tr('Siguiente', 'Next')),
                        ),
                      ],
                    ),
                  ),
                SliverList.builder(
                  itemCount: visibleEntries.length,
                  itemBuilder: (context, index) {
                    final entry = visibleEntries[index];
                    final sent = entry.status == ReportSyncStatus.sent;
                    final commonName =
                        entry.fields['nombre_comun']?.trim() ?? '';
                    final site = entry.fields['nombre_sitio']?.trim() ?? '';
                    final title = commonName.isNotEmpty
                        ? commonName
                        : site.isNotEmpty
                        ? site
                        : context.tr('Hallazgo', 'Finding');
                    final status = sent
                        ? context.tr('Enviado', 'Sent')
                        : context.tr(
                            'Guardado localmente · pendiente de envío',
                            'Saved locally · awaiting upload',
                          );
                    return Card(
                      margin: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 4,
                      ),
                      child: ListTile(
                        leading: const Icon(Icons.bug_report_outlined),
                        title: Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(status),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.push<void>(
                          context,
                          MaterialPageRoute(
                            builder: (_) => ReportDetailScreen(
                              report: {
                                ...entry.fields,
                                'fecha_creacion': entry.createdAt
                                    .toIso8601String(),
                              },
                              localPhoto: sent
                                  ? null
                                  : FileImage(
                                      File('${entry.folder.path}/photo'),
                                    ),
                              localTitle: title,
                              localStatus: status,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ],
          ),
        ),
      );
    },
  );
}
