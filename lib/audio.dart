import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

/// Hal duube oo app-ka oo dhan ah, si uu u sii socdo marka bogga laga baxo.
final recorder = AudioRecorder();
final player = AudioPlayer();
String? recordingId;
final clock = Stopwatch(); // ilbiriqsiyada duubka hadda

Future<Directory> audioDir() async {
  final d = await getApplicationDocumentsDirectory();
  return Directory('${d.path}/audio').create(recursive: true);
}

Future<List<File>> parts(String id) async => (await audioDir())
    .listSync()
    .whereType<File>()
    .where((f) => f.path.contains('/${id}_'))
    .toList()
  ..sort((a, b) => a.path.compareTo(b.path));

/// Wuxuu soo celiyaa false haddii makarafoonka la diido.
Future<bool> record(String id) async {
  if (recordingId == id) {
    await recorder.resume();
    clock.start();
    return true;
  }
  if (recordingId != null) await stopRecording();
  if (!await recorder.hasPermission()) return false;
  final d = await audioDir();
  await recorder.start(const RecordConfig(encoder: AudioEncoder.aacLc),
      path: '${d.path}/${id}_${DateTime.now().millisecondsSinceEpoch}.m4a');
  recordingId = id;
  clock
    ..reset()
    ..start();
  return true;
}

Future<void> pauseRecording(String id) async {
  if (recordingId != id) return;
  await recorder.pause();
  clock.stop();
}

Future<void> stopRecording([String? id]) async {
  if (id != null && recordingId != id) return;
  await recorder.stop();
  clock.stop();
  recordingId = null;
}
