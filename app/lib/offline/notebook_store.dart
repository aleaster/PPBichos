import '../api_config.dart';
import 'dart:convert';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

import 'offline_reports.dart';

Future<List<Map<String, dynamic>>> loadNotebooks({bool refresh = false}) async {
  final uid = FirebaseAuth.instance.currentUser?.uid;
  final root = await offlineReports.directory;
  await root.create(recursive: true);
  final key = base64Url.encode(utf8.encode(uid ?? 'guest'));
  final cache = File('${root.path}/notebooks_$key.json');
  var remote = <Map<String, dynamic>>[];
  if (uid != null) {
    try {
      if (await cache.exists()) {
        remote = (jsonDecode(await cache.readAsString()) as List)
            .cast<Map<String, dynamic>>();
      }
    } catch (_) {
      /* Local drafts remain available if cache is unreadable. */
    }
    if (refresh) {
      try {
        final token = await FirebaseAuth.instance.currentUser
            ?.getIdToken()
            .timeout(const Duration(seconds: 8));
        if (token != null && FirebaseAuth.instance.currentUser?.uid == uid) {
          final response = await http
              .get(
                Uri.parse('$apiBaseUrl/bitacoras'),
                headers: {'Authorization': 'Bearer $token'},
              )
              .timeout(const Duration(seconds: 8));
          if (response.statusCode == 200) {
            remote =
                (jsonDecode(utf8.decode(response.bodyBytes))['data'] as List)
                    .cast<Map<String, dynamic>>();
            await cache.writeAsString(jsonEncode(remote), flush: true);
          }
        }
      } catch (_) {
        /* Fall back to cached notebooks and local drafts. */
      }
    }
  }
  if (FirebaseAuth.instance.currentUser?.uid != uid) return [];
  final local = offlineReports.entries.where((e) => e.isNotebook).toList();
  final remoteIds = local.map((e) => e.serverId).whereType<String>().toSet();
  return [
    for (final entry in local)
      {
        'id_bitacora': 'local_${entry.id}',
        'nombre': entry.fields['nombre'],
        'descripcion': entry.fields['descripcion'],
        'fecha_creacion': entry.createdAt.toIso8601String(),
        'local': true,
        'sincronizada': entry.serverId != null,
      },
    ...remote.where((e) => !remoteIds.contains(e['id_bitacora'])),
  ];
}
