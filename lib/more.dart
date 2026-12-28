import 'store.dart';
import 'package:flutter/material.dart';
import 'home.dart';
import 'rooms.dart';
import 'session.dart';

class CategoriesPage extends StatefulWidget {
  const CategoriesPage({super.key, required this.room});
  final Row_ room;
  @override
  State<CategoriesPage> createState() => _CategoriesPageState();
}

class _CategoriesPageState extends State<CategoriesPage> {
  final name = TextEditingController(), cut = TextEditingController();
  late Future<List<Row_>> rows = load();

  Future<List<Row_>> load() =>
      store.from('categories')
      .select()
      .eq('room_id', widget.room['id'])
      .eq('deleted', false);

  Future<void> write(Future<void> Function() job) async {
    try {
      await job();
      if (mounted) {
        setState(() {
          rows = load();
        });
      }
    } catch (e) {
      if (mounted) say(context, 'Lama keydin');
    }
  }

  void add() {
    final d = double.tryParse(cut.text.trim());
    final n = name.text.trim();
    if (n.isEmpty || d == null || d <= 0) {
      say(context, 'Qor magaca iyo dhibcaha la jarayo');
      return;
    }
    write(() async {
      await store.from('categories').insert(
          {'id': uuid(), 'room_id': widget.room['id'], 'name': n, 'deduction': d, 'updated_at': now()});
      name.clear();
      cut.clear();
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Categories')),
        body: ListView(padding: const EdgeInsets.all(12), children: [
          TextField(
              controller: name,
              decoration: const InputDecoration(labelText: 'Magaca (Qalad)')),
          TextField(
              controller: cut,
              keyboardType: TextInputType.number,
              decoration:
                  const InputDecoration(labelText: 'Imisa ayuu jaraa? (2)')),
          const SizedBox(height: 8),
          FilledButton(onPressed: add, child: const Text('Ku dar')),
          FutureBuilder(
            future: rows,
            builder: (context, s) => Column(children: [
              for (final c in s.data ?? <Row_>[])
                ListTile(
                  title: Text(c['name']),
                  subtitle: Text('-${c['deduction']}'),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete, color: red),
                    onPressed: () => write(() => store.from('categories').update(
                        {'deleted': true, 'updated_at': now()}).eq(
                        'id', c['id'])),
                  ),
                ),
            ]),
          ),
        ]),
      );
}

class HistoryPage extends StatelessWidget {
  const HistoryPage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Tariikh')),
        body: db.auth.currentUser == null
            ? const Center(child: Text('Marka hore gal (Qolka)'))
            : FutureBuilder(
                future: store.from('sessions')
                    .select()
                    .eq('status', 'completed')
                    .isFilter('deleted_at', null)
                    .order('end_time'),
                builder: (context, s) => ListView(children: [
                  for (final x in s.data ?? <Row_>[])
                    ListTile(
                      leading: const Icon(Icons.history, color: green),
                      title: Text(x['name']),
                      subtitle: Text(DateTime.fromMillisecondsSinceEpoch(
                              x['end_time'] ?? 0)
                          .toString()
                          .substring(0, 16)),
                      onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => SessionPage(session: x))),
                    ),
                ]),
              ),
      );
}
