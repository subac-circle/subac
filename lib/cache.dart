import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'rooms.dart';

/// Kaydka telefoonka; user walba gooni ayuu u leeyahay.
Future<File> _file(String key) async {
  final d = await getApplicationDocumentsDirectory();
  return File('${d.path}/cache_${db.auth.currentUser?.id}_$key.json');
}

Future<List<Map<String, dynamic>>?> readCache(String key) async {
  try {
    final f = await _file(key);
    return List<Map<String, dynamic>>.from(
        jsonDecode(await f.readAsString()) as List);
  } catch (_) {
    return null;
  }
}

Future<void> writeCache(String key, List<dynamic> rows) async {
  try {
    await (await _file(key)).writeAsString(jsonEncode(rows));
  } catch (_) {}
}
