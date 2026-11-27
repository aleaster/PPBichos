import 'dart:async';
import 'dart:io';

import 'package:app_bichos/offline/report_queue.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory root;
  late File photo;
  final queues = <ReportQueue>[];

  setUp(() async {
    root = await Directory.systemTemp.createTemp('bichos_queue_');
    photo = await File('${root.path}/camera.jpg').writeAsBytes([1, 2, 3]);
  });
  tearDown(() async {
    for (final queue in queues) {
      queue.dispose();
    }
    queues.clear();
    await root.delete(recursive: true);
  });

  ReportQueue makeQueue(
    ReportSender send, {
    String? Function()? uid,
    NotebookSender? notebookSender,
  }) {
    final queue = ReportQueue(
      directory: Future.value(Directory('${root.path}/queue')),
      currentUid: uid ?? () => 'owner',
      send: send,
      sendNotebook: notebookSender,
    );
    queues.add(queue);
    return queue;
  }

  test(
    'photo and fields survive offline failure and queue recreation',
    () async {
      final first = makeQueue(
        (_, _, _, _) async => throw const SocketException('offline'),
      );
      await first.enqueue({'latitud': '1.2', 'descripcion': 'hallazgo'}, photo);
      await first.sync();
      expect(first.pending, 1);
      final originalDate = first.entries.single.createdAt.toIso8601String();
      expect(first.entries.single.status, ReportSyncStatus.failed);
      expect(first.entries.single.attempts, greaterThanOrEqualTo(1));
      expect(first.entries.single.error, 'Sin conexión con el servidor.');
      await photo.delete();
      var sent = 0;
      final second = makeQueue((uid, id, fields, image) async {
        expect(uid, 'owner');
        expect(id, matches(RegExp(r'^[a-f0-9]{48}$')));
        expect(fields['descripcion'], 'hallazgo');
        expect(fields['fecha_creacion'], originalDate);
        expect(await image.readAsBytes(), [1, 2, 3]);
        sent++;
      });
      await second.sync();
      await second.sync();
      expect(sent, 1);
      expect(second.pending, 0);
    },
  );

  test('pending reports are only sent under their owner account', () async {
    String? uid = 'owner';
    var online = false;
    var sent = 0;
    final queue = makeQueue((_, _, _, _) async {
      if (!online) throw const SocketException('offline');
      sent++;
    }, uid: () => uid);
    await queue.enqueue({}, photo);
    await queue.sync();
    online = true;
    uid = 'another-user';
    await queue.sync();
    uid = null;
    await queue.sync();
    expect(sent, 0);
    uid = 'owner';
    await queue.sync();
    expect(sent, 1);
  });

  test('overlapping sync requests send a report once', () async {
    final gate = Completer<void>();
    var calls = 0;
    final queue = makeQueue((_, _, _, _) async {
      calls++;
      await gate.future;
    });
    await queue.enqueue({}, photo);
    final first = queue.sync();
    final second = queue.sync();
    gate.complete();
    await Future.wait([first, second]);
    expect(calls, 1);
    expect(queue.pending, 0);
  });

  test('failed requests retain the same id for retry', () async {
    final ids = <String>[];
    var online = false;
    final queue = makeQueue((_, id, _, _) async {
      ids.add(id);
      if (!online) throw const SocketException('response lost');
    });
    await queue.enqueue({}, photo);
    await queue.sync();
    expect(queue.pending, 1);
    online = true;
    await queue.sync();
    expect(ids.length, greaterThanOrEqualTo(2));
    expect(ids.toSet().length, 1);
    expect(queue.pending, 0);
  });

  test('sent history survives recreation and is not sent again', () async {
    final queue = makeQueue((_, _, _, _) async {});
    await queue.enqueue({'nombre_sitio': 'Bosque'}, photo);
    await queue.sync();
    expect(queue.entries.single.status, ReportSyncStatus.sent);
    expect(queue.entries.single.sentAt, isNotNull);
    var calls = 0;
    final restored = makeQueue((_, _, _, _) async {
      calls++;
    });
    await restored.sync();
    expect(calls, 0);
    expect(restored.entries.single.status, ReportSyncStatus.sent);
    expect(restored.entries.single.fields['nombre_sitio'], 'Bosque');
    expect(restored.entries.single.attempts, 1);
    expect(restored.pending, 0);
  });

  test('individual retry leaves other failed reports pending', () async {
    var online = false;
    final queue = makeQueue((_, _, _, _) async {
      if (!online) throw const SocketException('offline');
    });
    await queue.enqueue({'nombre_sitio': 'Uno'}, photo);
    await queue.sync();
    await queue.enqueue({'nombre_sitio': 'Dos'}, photo);
    await queue.sync();
    final id = queue.entries.first.id;
    online = true;
    await queue.sync(reportId: id);
    expect(queue.pending, 1);
    expect(
      queue.entries.where((e) => e.status == ReportSyncStatus.sent).single.id,
      id,
    );
  });

  test(
    'guest captures survive restart without a session and bind once at login',
    () async {
      String? uid;
      var calls = 0;
      final first = makeQueue((_, _, _, _) async {
        calls++;
      }, uid: () => uid);
      await first.enqueue({'nombre_sitio': 'Sin internet'}, photo);
      await first.sync();
      expect(first.pending, 1);
      expect(first.entries.single.uid, '');
      expect(first.entries.single.attempts, 0);
      expect(calls, 0);
      final restored = makeQueue((owner, _, _, _) async {
        expect(owner, 'first-account');
        calls++;
      }, uid: () => uid);
      await restored.sync();
      expect(restored.entries.single.fields['nombre_sitio'], 'Sin internet');
      expect(calls, 0);
      uid = 'first-account';
      await restored.sync();
      expect(calls, 1);
      uid = 'second-account';
      await restored.sync();
      expect(restored.entries, isEmpty);
    },
  );

  test(
    'guest notebooks sync before reports and keep the remote association after restart',
    () async {
      String? uid;
      final first = makeQueue((_, _, _, _) async {}, uid: () => uid);
      final notebook = await first.enqueueNotebook('Salida al bosque', 'Notas');
      await first.sync();
      await first.enqueue({'id_bitacora': notebook}, photo);
      await first.sync();
      expect(first.pending, 2);
      final order = <String>[];
      uid = 'owner';
      final restored = makeQueue(
        (owner, _, fields, _) async {
          order.add('report');
          expect(fields['id_bitacora'], 'remote-notebook');
        },
        uid: () => uid,
        notebookSender: (owner, _, fields) async {
          order.add('notebook');
          expect(fields['nombre'], 'Salida al bosque');
          return 'remote-notebook';
        },
      );
      await restored.sync();
      expect(order, ['notebook', 'report']);
      expect(restored.pending, 0);
      expect(
        restored.entries.where((e) => e.isNotebook).single.serverId,
        'remote-notebook',
      );
    },
  );

  test(
    'a failed notebook keeps its reports waiting without sending ungrouped data',
    () async {
      var reports = 0;
      final queue = makeQueue(
        (_, _, _, _) async {
          reports++;
        },
        notebookSender: (_, _, _) async =>
            throw const SocketException('offline'),
      );
      final notebook = await queue.enqueueNotebook('Salida', '');
      await queue.sync();
      await queue.enqueue({'id_bitacora': notebook}, photo);
      await queue.sync();
      expect(reports, 0);
      expect(queue.pending, 2);
      expect(queue.entries.where((e) => !e.isNotebook).single.attempts, 0);
    },
  );
}
