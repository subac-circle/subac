import 'store.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'audio.dart';
import 'cache.dart';
import 'home.dart';
import 'stats.dart';
import 'quran_index.dart';
import 'turns.dart';
import 'rooms.dart';

typedef Row_ = Map<String, dynamic>;

Future<List<Row_>> membersOf(String roomId) => store.from('room_members')
    .select()
    .eq('room_id', roomId)
    .isFilter('deleted_at', null)
    .order('created_at');

class MembersPage extends StatefulWidget {
  const MembersPage({super.key, required this.room});
  final Row_ room;
  @override
  State<MembersPage> createState() => _MembersPageState();
}

class _MembersPageState extends State<MembersPage> {
  final name = TextEditingController();
  late Future<List<Row_>> rows = membersOf(widget.room['id']);

  Future<void> edit(Row_ m, {bool delete = false}) async {
    final c = TextEditingController(text: m['name']);
    final ok = await showDialog<bool>(
        context: context,
        builder: (d) => AlertDialog(
              title: Text(delete ? 'Ma tirtirtaa ${m['name']}?' : 'Magaca'),
              content: delete ? null : TextField(controller: c),
              actions: [
                FilledButton(
                    onPressed: () => Navigator.pop(d, true),
                    child: Text(delete ? 'Tirtir' : 'Keydi')),
              ],
            ));
    if (ok != true || c.text.trim().isEmpty) return;
    final t = now();
    await store.from('room_members').update({
      if (delete) 'deleted_at': t else 'name': c.text.trim(),
      'updated_at': t,
    }).eq('id', m['id']);
    if (mounted) {
      setState(() {
        rows = membersOf(widget.room['id']);
      });
    }
  }

  Future<void> add() async {
    var n = name.text.trim();
    if (n.isEmpty) return;
    try {
      if (RegExp(r'^\d{8}$').hasMatch(n)) {
        final found = await db
            .rpc('find_member', params: {'p_code': int.parse(n)}) as String?;
        if (found == null) {
          if (mounted) say(context, 'ID-gaas lama helin');
          return;
        }
        n = found;
      }
      name.clear();
      final t = now();
      await store.from('room_members').insert({
        'id': uuid(),
        'room_id': widget.room['id'],
        'name': n,
        'created_at': t,
        'updated_at': t,
      });
      if (mounted) {
        setState(() {
          rows = membersOf(widget.room['id']);
        });
      }
    } catch (e) {
      if (mounted) say(context, 'Xubinta lama darin');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Xubnaha')),
        body: Column(children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              controller: name,
              onSubmitted: (_) => add(),
              decoration: InputDecoration(
                labelText: 'Magaca ama ID-ga (8 lambar)',
                suffixIcon:
                    IconButton(icon: const Icon(Icons.add), onPressed: add),
              ),
            ),
          ),
          Expanded(
            child: FutureBuilder(
              future: rows,
              builder: (context, s) => ListView(children: [
                for (final m in s.data ?? <Row_>[])
                  ListTile(
                      leading: const Icon(Icons.person, color: green),
                      title: Text(m['name']),
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        IconButton(
                            icon: const Icon(Icons.edit),
                            onPressed: () => edit(m)),
                        IconButton(
                            icon: const Icon(Icons.delete, color: red),
                            onPressed: () => edit(m, delete: true)),
                      ])),
              ]),
            ),
          ),
        ]),
      );
}

class SessionPage extends StatefulWidget {
  const SessionPage({super.key, required this.session});
  final Row_ session;
  @override
  State<SessionPage> createState() => _SessionPageState();
}

class _SessionPageState extends State<SessionPage> {
  Row_ get x => widget.session;
  String get id => x['id'];
  String get status => x['status'];
  List<Row_> members = [], cats = [];
  Map<String, int> counts = {}; // "xubin|category" -> tirada
  Map<String, List<Row_>> marks = {}; // qaladaadka cod leh
  bool busy = true;
  List<File> audio = [];
  late final Timer tick;

  @override
  void initState() {
    super.initState();
    tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (status == 'running') setState(() {});
    });
    run(load);
  }

  @override
  void dispose() {
    tick.cancel();
    super.dispose();
  }

  Future<void> run(Future<void> Function() job) async {
    setState(() => busy = true);
    try {
      await job();
    } catch (e) {
      if (mounted) say(context, 'Khalad ayaa dhacay, mar kale isku day');
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> mic(Future<void> Function() job) async {
    try {
      await job();
    } catch (_) {
      if (mounted) say(context, 'Codka lama duubi karo');
    }
  }

  Future<void> beginAudio() => mic(() async {
        if (!await record(id) && mounted) {
          say(context, 'Oggolow makarafoonka si codka loo duubo');
        }
      });

  Future<void> load() async {
    audio = await parts(id);
    await Rules.load();
    final m = await readCache('m_$id'),
        c = await readCache('c_$id'),
        e = await readCache('e_$id');
    if (mounted && m != null && c != null && e != null) {
      setState(() => apply(m, c, e));
    }
    x.addAll(await store.from('sessions').select().eq('id', id).single());
    final fm = await store.from('session_members')
        .select()
        .eq('session_id', id)
        .order('sort', ascending: true);
    final fc =
        await store.from('session_categories').select().eq('session_id', id);
    final fe = await store.from('score_events')
        .select(
            'session_member_id, category_id, delta, audio_offset_s, created_at')
        .eq('session_id', id)
        .order('created_at', ascending: true);
    apply(fm, fc, fe);
    await writeCache('m_$id', fm);
    await writeCache('c_$id', fc);
    await writeCache('e_$id', fe);
  }

  void apply(List<Row_> m, List<Row_> c, List<Row_> events) {
    members = m;
    cats = c;
    counts = {};
    marks = {};
    for (final e in events) {
      final k = '${e['session_member_id']}|${e['category_id']}';
      final delta = e['delta'] as int;
      counts[k] = (counts[k] ?? 0) + delta;
      final list = marks.putIfAbsent(k, () => []);
      if (delta > 0 && e['audio_offset_s'] != null) {
        list.add(e);
      } else if (delta < 0 && list.isNotEmpty) {
        list.removeLast();
      }
    }
  }

  /// Duubka la bilaabay ka hor qaladka ugu dambeeya.
  File? partFor(Row_ e) {
    File? found;
    for (final f in audio) {
      final start = int.parse(f.path.split('_').last.split('.').first);
      if (start <= (e['created_at'] as int)) found = f;
    }
    return found;
  }

  Future<void> replay(Row_ e) => mic(() async {
        final f = partFor(e);
        if (f == null) return;
        final at = max(0, (e['audio_offset_s'] as num).floor() - 5);
        await player.play(DeviceFileSource(f.path),
            position: Duration(seconds: at));
      });

  double result(Row_ m) {
    var r = 100.0;
    for (final c in cats) {
      r -= (counts['${m['id']}|${c['category_id']}'] ?? 0) *
          (c['deduction'] as num);
    }
    return max(0.0, r);
  }

  Color tone(double r) => r >= 80
      ? green
      : r >= 50
          ? Colors.amber
          : red;

  bool get hasTurns =>
      x['type'] == 'listeningGroup' || x['type'] == 'competition';
  int get turn => members.isEmpty
      ? 0
      : (x['current_turn_index'] as int? ?? 0) % members.length;

  int get turnLeft {
    final since = x['turn_started_at'] as int?;
    final until = status == 'paused' ? x['paused_at'] as int? : null;
    final total = x['turn_duration_s'] as int? ?? 300;
    if (since == null) return total;
    return max(0, total - ((until ?? now()) - since) ~/ 1000);
  }

  int get startPage {
    try {
      return jsonDecode(x['quran_selections'])[0]['page'] as int;
    } catch (_) {
      return 1;
    }
  }

  Future<int> nextTurn() async {
    await run(() => save({
          'current_turn_index': (turn + 1) % members.length,
          'turn_started_at': now(),
        }));
    return turn;
  }

  Future<void> setDuration() async {
    final m = await showDialog<int>(
        context: context,
        builder: (c) => SimpleDialog(
              title: const Text('Waqtiga wareegga'),
              children: [
                for (final n in [1, 2, 3, 5, 7, 10, 15])
                  SimpleDialogOption(
                      onPressed: () => Navigator.pop(c, n),
                      child: Text('$n daqiiqo')),
              ],
            ));
    if (m != null) await run(() => save({'turn_duration_s': m * 60}));
  }

  Future<void> pickSurah() async {
    final index = await QIndex.load();
    if (!mounted) return;
    final p = await Navigator.push<int>(
        context, MaterialPageRoute(builder: (_) => IndexPage(index)));
    if (p != null) {
      await run(() => save({
            'quran_selections': jsonEncode([
              {'page': p}
            ])
          }));
    }
  }

  Future<void> openMushaf() async {
    final index = await QIndex.load();
    if (!mounted) return;
    await Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => SessionMushaf(
                  index: index,
                  page: startPage,
                  members: members,
                  cats: cats,
                  turn: turn,
                  onNext: hasTurns ? nextTurn : null,
                  onMistake: (m, c) => run(() => change(m, c, 1)),
                )));
    if (mounted) setState(() {});
  }

  double seconds() {
    var t = (x['elapsed_seconds'] as num? ?? 0).toDouble();
    final since = x['running_since'] as int?;
    if (since != null) t += max(0, now() - since) / 1000;
    return t;
  }

  Future<void> save(Row_ values) async {
    values['updated_at'] = now();
    await store.from('sessions').update(values).eq('id', id);
    x.addAll(values);
  }

  Future<void> start() async {
    final room = await membersOf(x['room_id']);
    final all = await store.from('categories')
        .select()
        .eq('room_id', x['room_id'])
        .eq('deleted', false);
    if (room.isEmpty || all.isEmpty) {
      if (mounted) say(context, 'Qolkan ku dar xubno iyo categories');
      return;
    }
    await store.from('session_categories').upsert([
      for (final c in all)
        {
          'session_id': id,
          'category_id': c['id'],
          'name': c['name'],
          'deduction': c['deduction'],
        }
    ], onConflict: 'session_id,category_id', ignoreDuplicates: true);
    final have = (await store.from('session_members')
            .select('source_member_id')
            .eq('session_id', id))
        .map((m) => m['source_member_id'])
        .toSet();
    final missing = [
      for (final (i, m) in room.indexed)
        if (!have.contains(m['id']))
          {
            'id': uuid(),
            'session_id': id,
            'source_member_id': m['id'],
            'name_snapshot': m['name'],
            'sort': i,
          }
    ];
    if (missing.isNotEmpty) await store.from('session_members').insert(missing);
    final t = now();
    await save({
      'status': 'running',
      'start_time': t,
      'running_since': t,
      'current_turn_index': 0,
      'turn_started_at': t,
    });
    await beginAudio();
    await load();
  }

  Future<void> pause() async {
    await mic(() => pauseRecording(id));
    await save({
        'status': 'paused',
        'elapsed_seconds': seconds(),
        'running_since': null,
        'paused_at': now(),
      });
  }

  Future<void> resume() async {
    final since = x['turn_started_at'] as int?;
    final paused = x['paused_at'] as int?;
    await save({
      'status': 'running',
      'running_since': now(),
      'paused_at': null,
      if (since != null && paused != null)
        'turn_started_at': since + now() - paused,
    });
    await beginAudio();
  }

  Future<void> stop() async {
    await mic(() => stopRecording(id));
    audio = await parts(id);
    await save({
        'status': 'completed',
        'elapsed_seconds': seconds(),
        'running_since': null,
        'paused_at': null,
        'end_time': now(),
      });
  }

  Future<void> change(Row_ m, Row_ c, int delta) async {
    final k = '${m['id']}|${c['category_id']}';
    if ((counts[k] ?? 0) + delta < 0) return;
    final at = delta > 0 && recordingId == id && status == 'running'
        ? clock.elapsedMilliseconds / 1000
        : null;
    final event = {
      'id': uuid(),
      'session_id': id,
      'session_member_id': m['id'],
      'category_id': c['category_id'],
      'delta': delta,
      'created_at': now(),
      'audio_offset_s': at,
    };
    await store.from('score_events').insert(event);
    if (at != null) marks.putIfAbsent(k, () => []).add(event);
    if (delta < 0 && (marks[k]?.isNotEmpty ?? false)) marks[k]!.removeLast();
    counts[k] = (counts[k] ?? 0) + delta;
  }

  @override
  Widget build(BuildContext context) {
    final live = status == 'running' || status == 'paused';
    final done = status == 'completed';
    final t = seconds().floor();
    String two(int n) => '$n'.padLeft(2, '0');
    final list = [...members];
    if (done) list.sort((a, b) => result(b).compareTo(result(a)));
    Widget button(String label, Color color, Future<void> Function() job) =>
        FilledButton(
            style: FilledButton.styleFrom(backgroundColor: color),
            onPressed: busy ? null : () => run(job),
            child: Text(label));
    return Scaffold(
      appBar: AppBar(title: Text(x['name'])),
      body: Column(children: [
        if (busy) const LinearProgressIndicator(),
        Container(
          width: double.infinity,
          margin: const EdgeInsets.all(10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
              gradient: const LinearGradient(
                  colors: [Color(0xFF0B1F63), Color(0xFF12300A)]),
              border: Border.all(color: green),
              borderRadius: BorderRadius.circular(22)),
          child: Column(children: [
            Text(
                status == 'running'
                    ? '● Fadhigu wuu socdaa'
                    : status == 'paused'
                        ? 'La hakiyay'
                        : done
                            ? 'Dhammaaday'
                            : 'Diyaar',
                style: const TextStyle(color: green)),
            Text('${two(t ~/ 3600)}:${two(t ~/ 60 % 60)}:${two(t % 60)}',
                style: const TextStyle(
                    fontSize: 44, fontWeight: FontWeight.bold)),
            Text('${members.length} xubnood'),
          ]),
        ),
        if (!done)
          Wrap(spacing: 10, children: [
            if (status == 'draft') button('Bilow Fadhi', green, start),
            if (status == 'running') button('Haki', brown, pause),
            if (status == 'paused') button('Sii wad', green, resume),
            if (live) button('Dhammee', red, stop),
          ]),
        if (!done)
          Wrap(spacing: 8, children: [
            OutlinedButton.icon(
                icon: const Icon(Icons.list),
                label: Text('Suurad • bog $startPage'),
                onPressed: busy ? null : pickSurah),
            if (live && members.isNotEmpty)
              OutlinedButton.icon(
                  icon: const Icon(Icons.menu_book),
                  label: const Text('Mushafka'),
                  onPressed: openMushaf),
          ]),
        if (live && hasTurns && members.isNotEmpty)
          Card(
            color: const Color(0xFF12300A),
            child: ListTile(
              leading: const Icon(Icons.record_voice_over, color: green),
              onTap: busy ? null : setDuration,
              title: Text('Hadda: ${members[turn]['name_snapshot']}'),
              subtitle: Text(
                  'Waqti: ${two(turnLeft ~/ 60)}:${two(turnLeft % 60)}',
                  style: TextStyle(color: turnLeft == 0 ? red : null)),
              trailing: FilledButton(
                  onPressed: busy ? null : nextTurn,
                  child: const Text('Xiga')),
            ),
          ),
        if (recordingId == id && status == 'running')
          const Text('● Codka waa la duubayaa', style: TextStyle(color: red)),
        if (!live)
          Wrap(spacing: 8, children: [
            for (final (i, f) in audio.indexed)
              OutlinedButton.icon(
                  icon: const Icon(Icons.play_arrow),
                  label: Text('Cod ${i + 1}'),
                  onPressed: () =>
                      mic(() => player.play(DeviceFileSource(f.path)))),
            if (audio.isNotEmpty)
              IconButton(
                  icon: const Icon(Icons.stop), onPressed: () => player.stop()),
          ]),
        if (live)
          const Text('Taabo: +1  •  Si dheer u hay: -1',
              style: TextStyle(fontSize: 11)),
        Expanded(
          child: ListView(children: [
            for (final (i, m) in list.indexed)
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                    color: const Color(0xFF0D1322),
                    border: Border.all(color: tone(result(m)), width: 1.5),
                    borderRadius: BorderRadius.circular(18)),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        CircleAvatar(
                            backgroundColor: tone(result(m)),
                            foregroundColor: Colors.white,
                            child: Text('${i + 1}')),
                        const SizedBox(width: 10),
                        Expanded(
                            child: Text(m['name_snapshot'],
                                style: const TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.bold))),
                        Text(
                            '${result(m).toStringAsFixed(result(m) % 1 == 0 ? 0 : 2)}%',
                            style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                                color: tone(result(m)))),
                      ]),
                      if (status != 'draft' && Rules.isLow(result(m)))
                        const Text('⚠ Wuu ka hooseeyaa xadka',
                            style: TextStyle(color: Colors.amber)),
                      if (status != 'draft' && Rules.penalty(result(m)) > 0)
                        Text(
                            '${Rules.v['name'] ?? 'Ciqaab'}: ${Rules.penalty(result(m))}',
                            style: const TextStyle(color: red)),
                      const SizedBox(height: 10),
                      LinearProgressIndicator(
                          value: result(m) / 100,
                          minHeight: 6,
                          borderRadius: BorderRadius.circular(6),
                          color: tone(result(m))),
                      Wrap(spacing: 8, children: [
                        for (final c in cats)
                          GestureDetector(
                            onLongPress: live && !busy
                                ? () => run(() => change(m, c, -1))
                                : null,
                            child: ActionChip(
                              label: Text(
                                  '${c['name']}  ${counts['${m['id']}|${c['category_id']}'] ?? 0}'),
                              onPressed: live && !busy
                                  ? () => run(() => change(m, c, 1))
                                  : null,
                            ),
                          ),
                      ]),
                      if (!live)
                        Wrap(spacing: 8, children: [
                          for (final c in cats)
                            for (final e in marks[
                                    '${m['id']}|${c['category_id']}'] ??
                                <Row_>[])
                              if (partFor(e) != null)
                                ActionChip(
                                  avatar: const Icon(Icons.play_circle,
                                      color: green),
                                  label: Text(
                                      '${c['name']} ${(e['audio_offset_s'] as num) ~/ 60}:${two((e['audio_offset_s'] as num).floor() % 60)}'),
                                  onPressed: () => replay(e),
                                ),
                        ]),
                    ]),
              ),
          ]),
        ),
      ]),
    );
  }
}
