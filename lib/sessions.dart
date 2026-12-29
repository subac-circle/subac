import 'package:flutter/material.dart';
import 'home.dart';
import 'rooms.dart';
import 'session.dart';
import 'store.dart';

const _groups = [
  ('Dhammaaday', ['completed']),
  ('Socda', ['running', 'paused']),
  ('Aan bilaaban', ['draft']),
];

Future<List<Row_>> sessionsIn(int group) async {
  if (db.auth.currentUser == null) return [];
  final all = await store
      .from('sessions')
      .select()
      .isFilter('deleted_at', null)
      .order('updated_at');
  return [
    for (final x in all)
      if (_groups[group].$2.contains(x['status'])) x
  ];
}

/// Fadhi socda: hal keliya toos u fur, kale liiska.
Future<void> openRunning(BuildContext context) async {
  final live = await sessionsIn(1);
  if (!context.mounted) return;
  await Navigator.push(
      context,
      MaterialPageRoute(
          builder: (_) => live.length == 1
              ? SessionPage(session: live.first)
              : const SessionsPage(initial: 1)));
}

class SessionsPage extends StatefulWidget {
  const SessionsPage({super.key, this.initial = 0});
  final int initial;
  @override
  State<SessionsPage> createState() => _SessionsPageState();
}

class _SessionsPageState extends State<SessionsPage> {
  Widget list(int group) => FutureBuilder(
        future: sessionsIn(group),
        builder: (context, s) {
          final rows = s.data ?? <Row_>[];
          if (rows.isEmpty) {
            return const Center(child: Text('Weli fadhi ma jiro'));
          }
          return ListView(children: [
            for (final x in rows)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.menu_book, color: green),
                  title: Text(x['name']),
                  subtitle: Text(DateTime.fromMillisecondsSinceEpoch(
                          x['updated_at'] ?? 0)
                      .toString()
                      .substring(0, 16)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () async {
                    await Navigator.push(context,
                        MaterialPageRoute(
                            builder: (_) => SessionPage(session: x)));
                    if (mounted) setState(() {});
                  },
                ),
              ),
          ]);
        },
      );

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 3,
        initialIndex: widget.initial,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Fadhiyo'),
            bottom: TabBar(
                tabs: [for (final g in _groups) Tab(text: g.$1)]),
          ),
          body: TabBarView(children: [list(0), list(1), list(2)]),
        ),
      );
}
