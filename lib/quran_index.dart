import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class QIndex {
  QIndex(this.surahs, this.juz, this.rubs);
  final List<(String, int)> surahs;
  final List<int> juz, rubs;

  static Future<QIndex> load() async {
    final j = jsonDecode(await rootBundle.loadString('assets/index.json'));
    return QIndex(
        [for (final s in j['s']) (s[0] as String, s[1] as int)],
        List<int>.from(j['j']),
        List<int>.from(j['r']));
  }
}

class IndexPage extends StatelessWidget {
  const IndexPage(this.q, {super.key});
  final QIndex q;

  Widget list(BuildContext c, List<(String, int)> items) => ListView.builder(
        itemCount: items.length,
        itemBuilder: (_, i) => ListTile(
          leading: Text('${i + 1}'),
          title: Text(items[i].$1),
          trailing: Text('Bog ${items[i].$2}'),
          onTap: () => Navigator.pop(c, items[i].$2),
        ),
      );

  @override
  Widget build(BuildContext context) {
    var search = '';
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('فهرس'),
          bottom: const TabBar(tabs: [
            Tab(text: 'Suurad'),
            Tab(text: 'Juz'),
            Tab(text: 'Xizib'),
            Tab(text: 'Maqro'),
          ]),
        ),
        body: TabBarView(children: [
          StatefulBuilder(
            builder: (c, set) => Column(children: [
              TextField(
                  decoration: const InputDecoration(
                      hintText: 'Raadi suurad ama qor lambarka bogga'),
                  onChanged: (v) => set(() => search = v),
                  onSubmitted: (v) {
                    final p = int.tryParse(v);
                    if (p != null && p >= 1 && p <= 604) Navigator.pop(c, p);
                  }),
              Expanded(
                  child: ListView(children: [
                for (final (i, s) in q.surahs.indexed)
                  if (search.isEmpty || s.$1.contains(search))
                    ListTile(
                      leading: Text('${i + 1}'),
                      title: Text(s.$1),
                      trailing: Text('Bog ${s.$2}'),
                      onTap: () => Navigator.pop(c, s.$2),
                    ),
              ])),
            ]),
          ),
          list(context, [
            for (final (i, p) in q.juz.indexed) ('Juz ${i + 1}', p)
          ]),
          list(context, [
            for (var i = 0; i < 60; i++) ('Xizib ${i + 1}', q.rubs[i * 4])
          ]),
          list(context, [
            for (final (i, p) in q.rubs.indexed)
              ('Xizib ${i ~/ 4 + 1} — Maqro ${i % 4 + 1}', p)
          ]),
        ]),
      ),
    );
  }
}
