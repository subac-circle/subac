import 'package:flutter/material.dart';
import 'home.dart';
import 'rooms.dart';
import 'session.dart';
import 'store.dart';

/// Qolalka iyo fadhiyada la tirtiray: soo celi ama gebi ahaan tirtir.
class BinPage extends StatefulWidget {
  const BinPage({super.key});
  @override
  State<BinPage> createState() => _BinPageState();
}

class _BinPageState extends State<BinPage> {
  late Future<List<(String, Row_)>> rows = load();

  Future<List<(String, Row_)>> load() async {
    final out = <(String, Row_)>[];
    for (final t in ['rooms', 'sessions']) {
      for (final x in await store.from(t).select()) {
        if (x['deleted_at'] != null) out.add((t, x));
      }
    }
    return out;
  }

  Future<void> act(Future<void> Function() job) async {
    try {
      await job();
    } catch (_) {
      if (mounted) say(context, 'Lama fulin');
    }
    if (mounted) {
      setState(() {
        rows = load();
      });
    }
  }

  Future<void> restore(String table, Row_ x) => act(() async {
        await store
            .from(table)
            .update({'deleted_at': null, 'updated_at': now()}).eq('id', x['id']);
      });

  Future<void> remove(String table, Row_ x) async {
    final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
              title: Text('Gebi ahaan ma tirtirtaa "${x['name']}"?'),
              content: const Text('Dib looma soo celin karo.'),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(c),
                    child: const Text('Maya')),
                FilledButton(
                    onPressed: () => Navigator.pop(c, true),
                    child: const Text('Tirtir')),
              ],
            ));
    if (ok == true) {
      await act(() async {
        await store.from(table).delete().eq('id', x['id']);
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Recycle Bin')),
        body: FutureBuilder(
          future: rows,
          builder: (context, s) {
            final list = s.data ?? [];
            if (list.isEmpty) {
              return const Center(child: Text('Waxba kuma jiraan'));
            }
            return ListView(children: [
              for (final (t, x) in list)
                ListTile(
                  leading: Icon(t == 'rooms' ? Icons.mosque : Icons.menu_book,
                      color: green),
                  title: Text(x['name']),
                  subtitle: Text(t == 'rooms' ? 'Qol' : 'Fadhi'),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    IconButton(
                        tooltip: 'Soo celi',
                        icon: const Icon(Icons.restore, color: green),
                        onPressed: () => restore(t, x)),
                    IconButton(
                        tooltip: 'Gebi ahaan tirtir',
                        icon: const Icon(Icons.delete_forever, color: red),
                        onPressed: () => remove(t, x)),
                  ]),
                ),
            ]);
          },
        ),
      );
}
