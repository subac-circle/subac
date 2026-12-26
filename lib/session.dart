import 'package:flutter/material.dart';
import 'home.dart';
import 'rooms.dart';

typedef Row_ = Map<String, dynamic>;

Future<List<Row_>> membersOf(String roomId) => db
    .from('room_members')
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

  Future<void> add() async {
    final n = name.text.trim();
    if (n.isEmpty) return;
    name.clear();
    try {
      final t = now();
      await db.from('room_members').insert({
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
                labelText: 'Magaca xubinta',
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
                      title: Text(m['name'])),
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
  late String status = widget.session['status'];
  List<Row_> members = [];
  Map<String, int> score = {};
  bool busy = true;
  String get id => widget.session['id'];

  @override
  void initState() {
    super.initState();
    run(load);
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

  Future<void> load() async {
    final m = await db
        .from('session_members')
        .select()
        .eq('session_id', id)
        .order('sort');
    final events = await db
        .from('score_events')
        .select('session_member_id, delta')
        .eq('session_id', id);
    final total = <String, int>{};
    for (final e in events) {
      final k = e['session_member_id'] as String;
      total[k] = (total[k] ?? 0) + (e['delta'] as int);
    }
    members = m;
    score = total;
  }

  Future<void> start() async {
    final room = await membersOf(widget.session['room_id']);
    if (room.isEmpty) {
      if (mounted) say(context, 'Marka hore xubno ku dar qolka');
      return;
    }
    final have = members.map((m) => m['source_member_id']).toSet();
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
    if (missing.isNotEmpty) {
      await db.from('session_members').insert(missing);
    }
    await setStatus('running', 'start_time');
    await load();
  }

  Future<void> setStatus(String value, String timeColumn) async {
    final t = now();
    await db
        .from('sessions')
        .update({'status': value, timeColumn: t, 'updated_at': t})
        .eq('id', id);
    status = value;
    widget.session['status'] = value;
  }

  Future<void> point(String member, int delta) async {
    await db.from('score_events').insert({
      'id': uuid(),
      'session_id': id,
      'session_member_id': member,
      'category_id': id,
      'delta': delta,
      'created_at': now(),
    });
    score[member] = (score[member] ?? 0) + delta;
  }

  @override
  Widget build(BuildContext context) {
    final running = status == 'running';
    return Scaffold(
      appBar: AppBar(title: Text(widget.session['name'])),
      floatingActionButton: status == 'completed'
          ? null
          : FloatingActionButton.extended(
              backgroundColor: running ? red : green,
              onPressed: busy
                  ? null
                  : () => run(running
                      ? () => setStatus('completed', 'end_time')
                      : start),
              label: Text(running ? 'Dhammee' : 'Bilow Fadhi'),
            ),
      body: Column(children: [
        if (busy) const LinearProgressIndicator(),
        Expanded(
          child: members.isEmpty
              ? const Center(child: Text('Taabo "Bilow Fadhi"'))
              : ListView(children: [
                  for (final m in members)
                    ListTile(
                      title: Text(m['name_snapshot']),
                      trailing:
                          Row(mainAxisSize: MainAxisSize.min, children: [
                        if (running)
                          IconButton(
                              icon: const Icon(Icons.remove_circle, color: red),
                              onPressed: busy
                                  ? null
                                  : () => run(() => point(m['id'], -1))),
                        Text('${score[m['id']] ?? 0}',
                            style: const TextStyle(fontSize: 20)),
                        if (running)
                          IconButton(
                              icon: const Icon(Icons.add_circle, color: green),
                              onPressed: busy
                                  ? null
                                  : () => run(() => point(m['id'], 1))),
                      ]),
                    ),
                ]),
        ),
      ]),
    );
  }
}
