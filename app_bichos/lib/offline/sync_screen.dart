import '../onboarding/interactive_tour.dart';
import 'package:flutter/material.dart';
import '../login_screen.dart';
import '../preferences.dart';

import 'report_queue.dart';

class SyncScreen extends StatelessWidget {
  const SyncScreen({super.key, required this.queue});

  final ReportQueue queue;

  String _date(BuildContext context, DateTime? value) {
    if (value == null) {
      return context.tr('Sin intentos todavía', 'No attempts yet');
    }
    final local = value.toLocal();
    String pad(int n) => '$n'.padLeft(2, '0');
    return '${pad(local.day)}/${pad(local.month)}/${local.year} '
        '${pad(local.hour)}:${pad(local.minute)}:${pad(local.second)}';
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: queue,
    builder: (context, _) {
      final entries = queue.entries;
      final sent = entries
          .where((e) => e.status == ReportSyncStatus.sent)
          .length;
      return Scaffold(
        appBar: AppBar(
          title: Text(context.tr('Sincronización', 'Synchronization')),
        ),
        body: RefreshIndicator(
          onRefresh: queue.sync,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              TourAnchor(
                id: 'sync.summary',
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              queue.syncing ? Icons.sync : Icons.cloud_outlined,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                queue.syncing
                                    ? context.tr(
                                        'Sincronizando datos…',
                                        'Synchronizing data…',
                                      )
                                    : context.tr(
                                        'Estado de sincronización',
                                        'Synchronization status',
                                      ),
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Text(
                          context.tr(
                            '${queue.pending} pendientes · $sent enviados',
                            '${queue.pending} pending · $sent sent',
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          context.tr(
                            'Los reportes y bitácoras se reintentan cada 30 segundos con conexión y sesión activa. Si cierras la app, retoma al abrirla.',
                            'Reports and notebooks retry every 30 seconds while online and signed in. Sync resumes when the app reopens.',
                          ),
                        ),
                        if (queue.lastSync != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            '${context.tr('Última revisión', 'Last check')}: ${_date(context, queue.lastSync)}',
                          ),
                        ],
                        if (queue.lastError != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            queue.lastError!,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                        ],
                        const SizedBox(height: 16),
                        if (queue.currentUid() == null) ...[
                          Text(
                            context.tr(
                              'Modo invitado: puedes guardar reportes y bitácoras. Para enviarlos, inicia sesión cuando tengas conexión; se vincularán a esa cuenta.',
                              'You can save reports and notebooks as a guest. Sign in when online to link them to your account and upload them.',
                            ),
                          ),
                          TextButton.icon(
                            onPressed: () =>
                                Navigator.of(context).pushAndRemoveUntil(
                                  MaterialPageRoute(
                                    builder: (_) => const LoginScreen(),
                                  ),
                                  (_) => false,
                                ),
                            icon: const Icon(Icons.login),
                            label: Text(
                              context.tr(
                                'Iniciar sesión para enviar',
                                'Sign in to upload',
                              ),
                            ),
                          ),
                        ],
                        FilledButton.icon(
                          onPressed: queue.syncing ? null : () => queue.sync(),
                          icon: const Icon(Icons.sync),
                          label: Text(
                            context.tr('Sincronizar ahora', 'Sync now'),
                          ),
                        ),
                        if (queue.syncing) ...[
                          const SizedBox(height: 12),
                          const LinearProgressIndicator(),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              if (entries.isEmpty)
                Padding(
                  padding: EdgeInsets.symmetric(vertical: 40, horizontal: 16),
                  child: Column(
                    children: [
                      Icon(Icons.cloud_done_outlined, size: 56),
                      SizedBox(height: 16),
                      Text(
                        context.tr(
                          'Todavía no hay reportes guardados',
                          'No saved reports yet',
                        ),
                      ),
                      SizedBox(height: 8),
                      Text(
                        context.tr(
                          'Tus próximos hallazgos aparecerán aquí con el detalle de su envío.',
                          'Your findings will appear here with upload details.',
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              for (final entry in entries) _report(context, entry),
            ],
          ),
        ),
      );
    },
  );

  Widget _report(BuildContext context, ReportSyncEntry entry) {
    final (label, icon, color) = switch (entry.status) {
      ReportSyncStatus.pending => (
        entry.uid.isEmpty
            ? context.tr('Guardado sin sesión', 'Saved as guest')
            : context.tr('Pendiente', 'Pending'),
        Icons.schedule,
        Colors.orange.shade800,
      ),
      ReportSyncStatus.sending => (
        context.tr('Enviando', 'Uploading'),
        Icons.sync,
        Colors.blue.shade700,
      ),
      ReportSyncStatus.failed => (
        context.tr('No se pudo enviar', 'Upload failed'),
        Icons.cloud_off_outlined,
        Colors.red.shade700,
      ),
      ReportSyncStatus.sent => (
        context.tr('Enviado', 'Sent'),
        Icons.cloud_done_outlined,
        Colors.green.shade700,
      ),
    };
    final site =
        entry.fields[entry.isNotebook ? 'nombre' : 'nombre_sitio']?.trim() ??
        '';
    final common = entry.fields['nombre_comun']?.trim() ?? '';
    final description = entry.fields['descripcion']?.trim() ?? '';
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              entry.isNotebook
                  ? context.tr('Bitácora', 'Notebook')
                  : context.tr('Reporte', 'Report'),
            ),
            Text(
              site.isEmpty
                  ? context.tr('Hallazgo registrado', 'Recorded finding')
                  : site,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(icon, color: color, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(color: color, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (common.isNotEmpty)
              Text('${context.tr('Nombre común', 'Common name')}: $common'),
            if (description.isNotEmpty) Text(description),
            Text(
              '${context.tr('Guardado', 'Saved')}: ${_date(context, entry.createdAt)}',
            ),
            Text(
              '${context.tr('Intentos de envío', 'Upload attempts')}: ${entry.attempts}',
            ),
            Text(
              '${context.tr('Último intento', 'Last attempt')}: ${_date(context, entry.lastAttempt)}',
            ),
            if (entry.sentAt != null)
              Text(
                '${context.tr('Confirmado', 'Confirmed')}: ${_date(context, entry.sentAt)}',
              ),
            if (entry.fields['latitud'] != null)
              Text(
                '${context.tr('Ubicación', 'Location')}: ${entry.fields['latitud']}, ${entry.fields['longitud']}',
              ),
            if (entry.error != null) ...[
              const SizedBox(height: 8),
              Text(
                '${context.tr('Último error', 'Last error')}: ${entry.error}',
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
              Text(
                context.tr(
                  'Tu reporte sigue guardado en el teléfono.',
                  'Your report is still saved on this device.',
                ),
              ),
            ],
            if (entry.status == ReportSyncStatus.sending) ...[
              const SizedBox(height: 12),
              const LinearProgressIndicator(),
            ],
            if (entry.status != ReportSyncStatus.sent)
              TextButton.icon(
                onPressed: queue.syncing
                    ? null
                    : () => queue.sync(reportId: entry.id),
                icon: const Icon(Icons.refresh),
                label: Text(
                  entry.isNotebook
                      ? context.tr(
                          'Reintentar esta bitácora',
                          'Retry this notebook',
                        )
                      : context.tr(
                          'Reintentar este reporte',
                          'Retry this report',
                        ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
