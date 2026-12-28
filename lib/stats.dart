import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'home.dart';
import 'rooms.dart';
import 'session.dart';
import 'store.dart';

/// Xeerarka ciqaabta (telefoonkan ayey ku kaydsan yihiin).
class Rules {
  static Map<String, dynamic> v = {};

  static Future<File> _file() async => File(
      '${(await getApplicationDocumentsDirectory()).path}/rules_${db.auth.currentUser?.id}.json');

  static Future<void> load() async {
    try {
      v = jsonDecode(await (await _file()).readAsString());
    } catch (_) {
      v = {};
    }
  }

  static Future<void> save() async =>
      (await _file()).writeAsString(jsonEncode(v));

  static double? num_(String k) => (v[k] as num?)?.toDouble();
  static bool isLow(double result) =>
      num_('pass') != null && result <= num_('pass')!;

  static double penalty(double result) {
    final step = num_('step') ?? 0;
    if (v['on'] != true || step <= 0) return 0;
    final units = ((max(0.0, 100 - result) / step) * 1000).round() / 1000;
    return units.floorToDouble() * (num_('times') ?? 0);
  }
}

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final c = {
    for (final k in ['pass', 'name', 'step', 'times']) k: TextEditingController()
  };
  bool on = false;

  @override
  void initState() {
    super.initState();
    Rules.load().then((_) {
      if (!mounted) return;
      for (final e in c.entries) {
        e.value.text = '${Rules.v[e.key] ?? ''}';
      }
      setState(() => on = Rules.v['on'] == true);
    });
  }

  Widget field(String k, String label, [bool number = true]) => TextField(
      controller: c[k],
      keyboardType: number ? TextInputType.number : TextInputType.text,
      decoration: InputDecoration(labelText: label));

  Future<void> save() async {
    Rules.v = {
      'on': on,
      'name': c['name']!.text.trim(),
      for (final k in ['pass', 'step', 'times'])
        k: double.tryParse(c[k]!.text.trim()),
    };
    await Rules.save();
    if (mounted) say(context, 'Waa la keydiyay');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Settings')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          field('pass', 'Dhibic hoose (tusaale 70)'),
          SwitchListTile(
              title: const Text('Ciqaab'),
              value: on,
              activeColor: green,
              onChanged: (x) => setState(() => on = x)),
          field('name', 'Magaca ciqaabta', false),
          field('step', 'Imisa dhibcood oo lumay = hal unug'),
          field('times', 'Unug kasta imisa ciqaab'),
          const SizedBox(height: 16),
          FilledButton(onPressed: save, child: const Text('Keydi')),
        ]),
      );
}

class Total {
  int sessions = 0, low = 0;
  double sum = 0, penalty = 0;
}

class StatsPage extends StatefulWidget {
  const StatsPage({super.key});
  @override
  State<StatsPage> createState() => _StatsPageState();
}

class _StatsPageState extends State<StatsPage> {
  String? room;
  late Future<(List<Row_>, Map<String, Total>, Map<String, int>, int)> data =
      load();

  Future<(List<Row_>, Map<String, Total>, Map<String, int>, int)> load() async {
    await Rules.load();
    final rooms = await store.from('rooms').select().isFilter('deleted_at', null);
    var q = store
        .from('sessions')
        .select()
        .eq('status', 'completed')
        .isFilter('deleted_at', null);
    if (room != null) q = q.eq('room_id', room!);
    final done = await q;
    final people = <String, Total>{};
    final mistakes = <String, int>{};
    for (final s in done) {
      final cats = await store
          .from('session_categories')
          .select()
          .eq('session_id', s['id']);
      final events =
          await store.from('score_events').select().eq('session_id', s['id']);
      final members = await store
          .from('session_members')
          .select()
          .eq('session_id', s['id']);
      for (final m in members) {
        var result = 100.0;
        for (final c in cats) {
          var n = 0;
          for (final e in events) {
            if (e['session_member_id'] == m['id'] &&
                e['category_id'] == c['category_id']) {
              n += e['delta'] as int;
            }
          }
          result -= n * (c['deduction'] as num);
          mistakes[c['name']] = (mistakes[c['name']] ?? 0) + n;
        }
        result = max(0.0, result);
        final t = people.putIfAbsent(m['name_snapshot'], Total.new);
        t.sessions++;
        t.sum += result;
        t.penalty += Rules.penalty(result);
        if (Rules.isLow(result)) t.low++;
      }
    }
    return (rooms, people, mistakes, done.length);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Statistics')),
        body: FutureBuilder(
          future: data,
          builder: (context, s) {
            if (!s.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final (rooms, people, mistakes, count) = s.data!;
            final ranked = people.entries.toList()
              ..sort((a, b) => (b.value.sum / b.value.sessions)
                  .compareTo(a.value.sum / a.value.sessions));
            final worst = mistakes.entries.toList()
              ..sort((a, b) => b.value.compareTo(a.value));
            return ListView(padding: const EdgeInsets.all(12), children: [
              DropdownButton<String?>(
                value: room,
                isExpanded: true,
                items: [
                  const DropdownMenuItem(
                      value: null, child: Text('Dhammaan qolalka')),
                  for (final r in rooms)
                    DropdownMenuItem(
                        value: r['id'] as String, child: Text(r['name'])),
                ],
                onChanged: (v) => setState(() {
                  room = v;
                  data = load();
                }),
              ),
              Text('Fadhiyada dhammaaday: $count',
                  style: const TextStyle(fontSize: 18, color: green)),
              for (final (i, e) in ranked.indexed)
                Card(
                  child: ListTile(
                    leading: CircleAvatar(child: Text('${i + 1}')),
                    title: Text(e.key),
                    subtitle: Text(
                        '${e.value.sessions} fadhi • hoos u dhac ${e.value.low}'
                        '${e.value.penalty > 0 ? ' • ${Rules.v['name'] ?? 'Ciqaab'}: ${e.value.penalty}' : ''}'),
                    trailing: Text(
                        '${(e.value.sum / e.value.sessions).toStringAsFixed(1)}%',
                        style: const TextStyle(fontSize: 18)),
                  ),
                ),
              if (worst.isNotEmpty)
                const Padding(
                    padding: EdgeInsets.only(top: 12),
                    child: Text('Qaladaadka ugu badan')),
              for (final e in worst)
                ListTile(title: Text(e.key), trailing: Text('${e.value}')),
            ]);
          },
        ),
      );
}
