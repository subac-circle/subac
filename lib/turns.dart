import 'package:flutter/material.dart';
import 'home.dart';
import 'quran.dart';
import 'quran_index.dart';
import 'session.dart';

/// Mushafka fadhiga: qaladka waxaa lagu calaamadiyaa hoosta.
class SessionMushaf extends StatefulWidget {
  const SessionMushaf(
      {super.key,
      required this.index,
      required this.page,
      required this.members,
      required this.cats,
      required this.turn,
      required this.onMistake,
      this.onNext});
  final QIndex index;
  final int page, turn;
  final List<Row_> members, cats;
  final Future<void> Function(Row_ member, Row_ cat) onMistake;
  final Future<int> Function()? onNext;

  @override
  State<SessionMushaf> createState() => _SessionMushafState();
}

class _SessionMushafState extends State<SessionMushaf> {
  late final pages = PageController(initialPage: widget.page - 1);
  late int reader = widget.turn;
  bool busy = false;

  Future<void> run(Future<void> Function() job) async {
    setState(() => busy = true);
    await job();
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.members[reader % widget.members.length];
    return Scaffold(
      appBar: AppBar(
        title: widget.onNext != null
            ? Text(m['name_snapshot'])
            : DropdownButton<int>(
                value: reader % widget.members.length,
                items: [
                  for (final (i, x) in widget.members.indexed)
                    DropdownMenuItem(value: i, child: Text(x['name_snapshot']))
                ],
                onChanged: (v) => setState(() => reader = v!)),
        actions: [
          if (widget.onNext != null)
            TextButton.icon(
                icon: const Icon(Icons.skip_next),
                label: const Text('Xiga'),
                onPressed: busy
                    ? null
                    : () => run(() async => reader = await widget.onNext!())),
        ],
      ),
      body: Column(children: [
        Expanded(
          child: ColoredBox(
            color: const Color(0xFFF7F2E7),
            child: PageView.builder(
                controller: pages,
                reverse: true,
                itemCount: 604,
                itemBuilder: (_, i) =>
                    MushafPage(i + 1, widget.index, key: ValueKey(i))),
          ),
        ),
        SafeArea(
          top: false,
          child: Wrap(spacing: 8, children: [
            for (final c in widget.cats)
              ActionChip(
                  avatar: const Icon(Icons.add, color: green),
                  label: Text(c['name']),
                  onPressed:
                      busy ? null : () => run(() => widget.onMistake(m, c))),
          ]),
        ),
      ]),
    );
  }
}
