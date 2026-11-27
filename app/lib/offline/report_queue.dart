import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';

typedef ReportSender =
    Future<void> Function(
      String uid,
      String id,
      Map<String, String> fields,
      File image,
    );

enum ReportSyncStatus { pending, sending, failed, sent }

typedef NotebookSender =
    Future<String> Function(String uid, String id, Map<String, String> fields);

class ReportSyncEntry {
  ReportSyncEntry({
    required this.uid,
    required this.id,
    required this.fields,
    required this.createdAt,
    required this.folder,
    this.attempts = 0,
    this.status = ReportSyncStatus.pending,
    this.error,
    this.lastAttempt,
    this.sentAt,
    this.isNotebook = false,
    this.serverId,
  });

  String uid;
  final String id;
  final Map<String, String> fields;
  final DateTime createdAt;
  final Directory folder;
  int attempts;
  ReportSyncStatus status;
  String? error;
  DateTime? lastAttempt;
  DateTime? sentAt;
  final bool isNotebook;
  String? serverId;
}

/// Each report becomes visible to the sender only after its photo and metadata
/// have been flushed. Acknowledged reports are renamed before cleanup.
class ReportQueue extends ChangeNotifier {
  ReportQueue({
    required this.directory,
    required this.currentUid,
    required this.send,
    this.sendNotebook,
  });

  final Future<Directory> directory;
  final String? Function() currentUid;
  final ReportSender send;
  final NotebookSender? sendNotebook;
  Timer? _timer;
  Future<void>? _sync;
  int pending = 0;
  String? lastError;
  bool syncing = false;
  DateTime? lastSync;
  final Map<String, ReportSyncEntry> _entries = {};

  List<ReportSyncEntry> get entries =>
      _entries.values
          .where(
            (entry) => entry.uid == (currentUid() ?? '') || entry.uid.isEmpty,
          )
          .toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  Future<void> _saveState(ReportSyncEntry entry) async {
    final draft = File('${entry.folder.path}/state.tmp');
    await draft.writeAsString(
      jsonEncode({
        'attempts': entry.attempts,
        'error': entry.error,
        'lastAttempt': entry.lastAttempt?.toIso8601String(),
        'sentAt': entry.sentAt?.toIso8601String(),
        'owner': entry.uid,
        'serverId': entry.serverId,
      }),
      flush: true,
    );
    await draft.rename('${entry.folder.path}/state.json');
  }

  void start() {
    _timer ??= Timer.periodic(
      const Duration(seconds: 30),
      (_) => unawaited(sync()),
    );
    unawaited(sync());
  }

  Future<void> enqueue(Map<String, String> fields, File image) async {
    await _enqueue(fields, image, false);
  }

  Future<String> enqueueNotebook(String name, String description) async {
    if (name.trim().isEmpty) {
      throw ArgumentError('Escribe un nombre para la bitácora.');
    }
    return _enqueue(
      {'nombre': name.trim(), 'descripcion': description.trim()},
      null,
      true,
    );
  }

  Future<String> _enqueue(
    Map<String, String> fields,
    File? image,
    bool isNotebook,
  ) async {
    final uid = currentUid() ?? '';
    final createdAt = DateTime.now().toUtc();
    final random = Random.secure();
    final id = List.generate(
      24,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    final root = await directory;
    final folder = await Directory('${root.path}/$id').create(recursive: true);
    // Copy bytes rather than retaining the camera's temporary file path.
    if (image != null) {
      await File(
        '${folder.path}/photo',
      ).writeAsBytes(await image.readAsBytes(), flush: true);
    }
    final draft = File('${folder.path}/draft.json');
    await draft.writeAsString(
      jsonEncode({
        'uid': uid,
        'id': id,
        'fields': fields,
        'isNotebook': isNotebook,
        'createdAt': createdAt.toIso8601String(),
      }),
      flush: true,
    );
    await draft.rename('${folder.path}/ready.json');
    _entries[id] = ReportSyncEntry(
      uid: uid,
      id: id,
      fields: Map.unmodifiable(fields),
      createdAt: createdAt,
      folder: folder,
      isNotebook: isNotebook,
    );
    pending++;
    notifyListeners();
    unawaited(sync());
    return 'local_$id';
  }

  Future<void> sync({String? reportId}) =>
      _sync ??= _run(reportId).whenComplete(() => _sync = null);

  Future<void> _run(String? reportId) async {
    syncing = true;
    notifyListeners();
    try {
      final root = await directory;
      await root.create(recursive: true);
      final uid = currentUid();
      lastError = null;
      final entries = <({File metadata, Map<String, dynamic> data})>[];
      await for (final folder in root.list()) {
        if (folder is! Directory) continue;
        var metadata = File('${folder.path}/ready.json');
        final sent = !await metadata.exists();
        if (sent) metadata = File('${folder.path}/sent.json');
        if (!await metadata.exists()) continue;
        try {
          final data =
              jsonDecode(await metadata.readAsString()) as Map<String, dynamic>;
          final stateFile = File('${folder.path}/state.json');
          final state = await stateFile.exists()
              ? jsonDecode(await stateFile.readAsString())
                    as Map<String, dynamic>
              : <String, dynamic>{};
          final owner = (state['owner'] ?? data['uid'] ?? '') as String;
          if (owner.isNotEmpty && owner != uid) continue;
          final entry = ReportSyncEntry(
            uid: owner,
            id: data['id'] as String,
            fields: Map<String, String>.from(data['fields'] as Map),
            createdAt: DateTime.parse(data['createdAt'] as String),
            folder: folder,
            isNotebook: data['isNotebook'] == true,
            serverId: state['serverId'] as String?,
            attempts: (state['attempts'] as int?) ?? 0,
            error: state['error'] as String?,
            lastAttempt: DateTime.tryParse(
              state['lastAttempt'] as String? ?? '',
            ),
            sentAt: DateTime.tryParse(state['sentAt'] as String? ?? ''),
            status: sent
                ? ReportSyncStatus.sent
                : state['error'] != null
                ? ReportSyncStatus.failed
                : ReportSyncStatus.pending,
          );
          _entries[entry.id] = entry;
          if (!sent) entries.add((metadata: metadata, data: data));
        } catch (_) {
          lastError =
              'Hay un pendiente que no se pudo leer. Se conserva en el dispositivo.';
        }
      }
      pending = this.entries
          .where((e) => e.status != ReportSyncStatus.sent)
          .length;
      notifyListeners();
      if (uid == null) {
        return;
      }
      // Bind all guest drafts to the first account before sending any item.
      if (currentUid() != uid) return;
      for (final item in this.entries.where((e) => e.uid.isEmpty)) {
        item.uid = uid;
        await _saveState(item);
      }
      entries.sort(
        (a, b) => (b.data['isNotebook'] == true ? 1 : 0).compareTo(
          a.data['isNotebook'] == true ? 1 : 0,
        ),
      );
      for (final entry in entries) {
        if (currentUid() != uid) break;
        final item = _entries[entry.data['id']]!;
        if (reportId != null && item.id != reportId && !item.isNotebook) {
          continue;
        }
        try {
          final fields = Map<String, String>.from(item.fields);
          final notebookId = fields['id_bitacora'];
          if (!item.isNotebook &&
              notebookId != null &&
              notebookId.startsWith('local_')) {
            final parent = _entries[notebookId.substring(6)];
            if (parent == null ||
                parent.uid != uid ||
                parent.status != ReportSyncStatus.sent ||
                parent.serverId == null) {
              item.error = 'Esperando el envío de la bitácora asociada.';
              await _saveState(item);
              continue;
            }
            fields['id_bitacora'] = parent.serverId!;
          }
          item.status = ReportSyncStatus.sending;
          item.attempts++;
          item.lastAttempt = DateTime.now();
          item.error = null;
          await _saveState(item);
          notifyListeners();
          if (item.isNotebook) {
            if (sendNotebook == null) {
              throw StateError('Envío de bitácoras no configurado');
            }
            item.serverId = await sendNotebook!(uid, item.id, fields);
            // Persist the remote mapping before acknowledging the notebook.
            await _saveState(item);
          } else {
            fields['fecha_creacion'] = item.createdAt.toUtc().toIso8601String();
            await send(
              uid,
              entry.data['id'] as String,
              fields,
              File('${entry.metadata.parent.path}/photo'),
            );
          }
          await entry.metadata.rename(
            '${entry.metadata.parent.path}/sent.json',
          );
          pending--;
          item.status = ReportSyncStatus.sent;
          item.sentAt = DateTime.now();
          lastError = null;
          notifyListeners();
          try {
            await _saveState(item);
            final photo = File('${item.folder.path}/photo');
            if (await photo.exists()) await photo.delete();
          } catch (_) {
            /* Already acknowledged. */
          }
        } catch (error) {
          item.status = ReportSyncStatus.failed;
          item.error = switch (error) {
            SocketException() => 'Sin conexión con el servidor.',
            TimeoutException() => 'El servidor tardó demasiado en responder.',
            _ => error.toString(),
          };
          try {
            await _saveState(item);
          } catch (_) {
            /* Retain ready.json. */
          }
          lastError =
              'Envío pendiente. Se reintentará automáticamente con conexión y sesión activa.';
          // Keep other reports eligible (one invalid report must not block them).
        }
      }
    } catch (_) {
      lastError = 'No se pudo acceder a los pendientes del dispositivo.';
    } finally {
      syncing = false;
      lastSync = DateTime.now();
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
