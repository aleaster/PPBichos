import 'dart:io';

import 'package:path_provider/path_provider.dart';

class TourStore {
  TourStore({Future<Directory>? directory})
    : directory = directory ?? getApplicationSupportDirectory();

  final Future<Directory> directory;

  Future<bool> hasSeenTour() async {
    try {
      return await File(
        '${(await directory).path}/interactive_tour_v2',
      ).exists();
    } catch (_) {
      return false;
    }
  }

  Future<void> markSeen() async {
    final root = await directory;
    await root.create(recursive: true);
    final draft = File('${root.path}/interactive_tour_v2.tmp');
    await draft.writeAsString('seen', flush: true);
    await draft.rename('${root.path}/interactive_tour_v2');
  }
}
