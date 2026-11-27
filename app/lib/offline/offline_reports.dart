import '../api_config.dart';
import 'dart:convert';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'report_queue.dart';

final offlineReports = ReportQueue(
  directory: getApplicationSupportDirectory().then(
    (root) => Directory('${root.path}/pending_reports'),
  ),
  currentUid: () => FirebaseAuth.instance.currentUser?.uid,
  sendNotebook: (uid, id, fields) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.uid != uid) {
      throw StateError('Sesión no disponible');
    }
    final token = await user.getIdToken().timeout(const Duration(seconds: 20));
    if (token == null || FirebaseAuth.instance.currentUser?.uid != uid) {
      throw StateError('La sesión cambió');
    }
    final response = await http
        .post(
          Uri.parse('$apiBaseUrl/bitacoras'),
          headers: {'Authorization': 'Bearer $token'},
          body: {...fields, 'id_cliente': id},
        )
        .timeout(const Duration(seconds: 30));
    if (response.statusCode != 200) {
      throw StateError('Bitácora rechazada (HTTP ${response.statusCode}).');
    }
    final body = jsonDecode(utf8.decode(response.bodyBytes));
    if (body is! Map ||
        body['exito'] != true ||
        body['id_bitacora'] is! String) {
      throw StateError('Bitácora sin confirmar');
    }
    return body['id_bitacora'] as String;
  },
  send: (uid, id, fields, image) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.uid != uid) {
      throw StateError('Sesión no disponible');
    }
    final token = await user.getIdToken().timeout(const Duration(seconds: 20));
    if (token == null || FirebaseAuth.instance.currentUser?.uid != uid) {
      throw StateError('La sesión cambió');
    }
    final client = http.Client();
    try {
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('$apiBaseUrl/reportar'),
      );
      request.headers['Authorization'] = 'Bearer $token';
      request.fields.addAll({...fields, 'id_cliente': id});
      request.files.add(
        await http.MultipartFile.fromPath(
          'imagen',
          image.path,
          filename: 'captura.jpg',
        ),
      );
      final response = await (() async {
        final stream = await client.send(request);
        return http.Response.fromStream(stream);
      })().timeout(const Duration(seconds: 60));
      if (response.statusCode != 200) {
        throw StateError(
          'El servidor rechazó el envío (HTTP ${response.statusCode}).',
        );
      }
      final body = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode != 200 || body is! Map || body['exito'] != true) {
        throw StateError('El servidor no confirmó el reporte');
      }
    } finally {
      client.close();
    }
  },
);
