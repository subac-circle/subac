import 'dart:convert';
import 'dart:io';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'home.dart';
import 'rooms.dart';
import 'stats.dart';
import 'store.dart';

// Sida ay isugu xiran yihiin ayaa loo kala horraysiiyay.
const _order = [
  'rooms', 'categories', 'room_members', 'sessions',
  'session_members', 'session_categories', 'score_events'
];

class BackupPage extends StatefulWidget {
  const BackupPage({super.key});
  @override
  State<BackupPage> createState() => _BackupPageState();
}

class _BackupPageState extends State<BackupPage> {
  bool busy = false;

  Future<void> run(Future<void> Function() job) async {
    setState(() => busy = true);
    try {
      await job();
    } catch (_) {
      if (mounted) say(context, 'Lama fulin. Hubi faylka');
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> export() async {
    await store.open();
    await Rules.load();
    final dir = await getTemporaryDirectory();
    final day = DateTime.now().toIso8601String().substring(0, 10);
    final file = File('${dir.path}/subac-backup-$day.json');
    await file.writeAsString(jsonEncode(
        {'app': 'subac', 'data': store.data, 'rules': Rules.v}));
    await Share.shareXFiles([XFile(file.path)], text: 'Subac Quran backup');
  }

  Future<void> restore() async {
    final picked = await openFile();
    if (picked == null) return;
    final j = jsonDecode(await picked.readAsString()) as Map;
    if (j['app'] != 'subac') throw const FormatException();
    for (final t in _order) {
      final rows = [
        for (final r in (j['data'][t] as List? ?? []))
          Map<String, dynamic>.from(r)..remove('user_id')
      ];
      if (rows.isEmpty) continue;
      // Wixii horay u jiray lama beddelo.
      await store.from(t).upsert(rows,
          onConflict: t == 'session_categories'
              ? 'session_id,category_id'
              : 'id',
          ignoreDuplicates: true);
    }
    Rules.v = Map<String, dynamic>.from(j['rules'] ?? {});
    await Rules.save();
    if (mounted) say(context, 'Xogta waa la soo celiyay');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Backup')),
        body: ListView(padding: const EdgeInsets.all(20), children: [
          if (busy) const LinearProgressIndicator(),
          const Icon(Icons.backup, size: 90, color: green),
          const SizedBox(height: 16),
          FilledButton.icon(
              icon: const Icon(Icons.upload_file),
              label: const Text('Samee Backup'),
              onPressed: busy ? null : () => run(export)),
          const SizedBox(height: 12),
          OutlinedButton.icon(
              icon: const Icon(Icons.download),
              label: const Text('Soo celi Backup'),
              onPressed: busy ? null : () => run(restore)),
          const SizedBox(height: 16),
          const Text(
              'Codka la duubay backup-ka kuma jiro. Faylka meel ammaan ah ku hay.',
              textAlign: TextAlign.center),
        ]),
      );
}
