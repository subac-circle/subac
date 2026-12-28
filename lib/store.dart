import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'rooms.dart';

typedef R = Map<String, dynamic>;

/// Offline marka hore: akhris iyo qoraal telefoonka, kadib Supabase.
final store = Store();

const _tables = [
  'rooms', 'room_members', 'sessions', 'categories',
  'session_members', 'session_categories', 'score_events'
];
const _defaults = <String, R>{
  'categories': {'deleted': false},
  'sessions': {
    'status': 'draft',
    'elapsed_seconds': 0,
    'current_turn_index': 0,
    'turn_duration_s': 300,
    'quran_selections': '[]',
  },
};

class Store {
  Map<String, List<R>> data = {};
  List<R> outbox = [];
  final pending = ValueNotifier<int>(0);
  String? _user;
  File? _file;
  bool _syncing = false;
  Timer? _timer;

  Q from(String t) => Q(this, t);

  Future<void> open() async {
    final id = db.auth.currentUser?.id;
    if (id == _user && _file != null) return;
    final dir = await getApplicationDocumentsDirectory();
    final f = File('${dir.path}/store_$id.json');
    data = {};
    outbox = [];
    try {
      final j = jsonDecode(await f.readAsString());
      for (final e in (j['data'] as Map).entries) {
        data[e.key] = List<R>.from(e.value);
      }
      outbox = List<R>.from(j['outbox']);
    } catch (_) {}
    _user = id;
    _file = f;
    pending.value = outbox.length;
    _timer ??= Timer.periodic(const Duration(seconds: 30), (_) {
      if (outbox.isNotEmpty) sync();
    });
  }

  void save() {
    _file?.writeAsStringSync(jsonEncode({'data': data, 'outbox': outbox}));
    pending.value = outbox.length;
  }

  Future<void> _send(R op) async {
    final t = db.from(op['t']);
    if (op['kind'] == 'insert') {
      await t.insert(op['data']);
    } else if (op['kind'] == 'upsert') {
      await t.upsert(op['data'],
          onConflict: op['onConflict'], ignoreDuplicates: true);
    } else if (op['kind'] == 'delete') {
      var q = t.delete();
      for (final f in op['filters'] as List) {
        q = q.eq(f[1], f[2]);
      }
      await q;
    } else {
      var q = t.update(op['data']);
      for (final f in op['filters'] as List) {
        q = f[0] == 'in'
            ? q.inFilter(f[1], List.from(f[2]))
            : q.eq(f[1], f[2]);
      }
      await q;
    }
  }

  Future<void> sync({bool pull = false}) async {
    await open();
    if (_syncing || _user == null) return;
    _syncing = true;
    try {
      while (outbox.isNotEmpty) {
        try {
          await _send(outbox.first).timeout(const Duration(seconds: 20));
        } on PostgrestException catch (e) {
          // Duplicate ama diidmo joogto ah: ha xannibin safka.
          final code = e.code ?? '';
          if (!code.startsWith('23') && code != '42501') rethrow;
        }
        outbox.removeAt(0);
        save();
      }
      if (pull) {
        final fresh = <String, List<R>>{};
        for (final t in _tables) {
          final all = <R>[];
          while (true) {
            final part = await db
                .from(t)
                .select()
                .range(all.length, all.length + 999)
                .timeout(const Duration(seconds: 20));
            all.addAll(part);
            if (part.length < 1000) break;
          }
          fresh[t] = all;
        }
        if (outbox.isEmpty) {
          data = fresh;
          save();
        }
      }
    } catch (_) {
      // Offline: mar dambe ayaa la isku dayi.
    } finally {
      _syncing = false;
    }
  }
}

class Q implements Future<List<R>> {
  Q(this.s, this.table);
  final Store s;
  final String table;
  final _filters = <List<dynamic>>[];
  String _cols = '*';
  String? _order;
  bool _asc = false;
  R? _op;

  Q select([String cols = '*']) => this.._cols = cols;
  Q eq(String c, Object v) => this.._filters.add(['eq', c, v]);
  Q neq(String c, Object v) => this.._filters.add(['neq', c, v]);
  Q isFilter(String c, Object? v) => this.._filters.add(['eq', c, v]);
  Q inFilter(String c, List v) => this.._filters.add(['in', c, v]);
  Q order(String c, {bool ascending = false}) => this
    .._order = c
    .._asc = ascending;
  Q insert(Object d) => this.._op = {'kind': 'insert', 'data': d};
  Q delete() => this.._op = {'kind': 'delete', 'data': null};
  Q update(R d) => this.._op = {'kind': 'update', 'data': d};
  Q upsert(List<R> d, {String? onConflict, bool ignoreDuplicates = false}) =>
      this.._op = {'kind': 'upsert', 'data': d, 'onConflict': onConflict};
  Future<R> single() => _run().then((r) => r.first);

  bool _match(R row) => _filters.every((f) => switch (f[0]) {
        'eq' => row[f[1]] == f[2],
        'neq' => row[f[1]] != f[2],
        _ => (f[2] as List).contains(row[f[1]]),
      });

  Future<List<R>> _run() async {
    await s.open();
    final rows = s.data.putIfAbsent(table, () => []);
    final op = _op;
    if (op != null) {
      final d = op['data'];
      if (op['kind'] == 'delete') {
        rows.removeWhere(_match);
      } else if (op['kind'] == 'update') {
        for (final row in rows.where(_match)) {
          row.addAll(d as R);
        }
      } else {
        for (final n in d is List ? d : [d]) {
          final keys = (op['onConflict'] as String?)?.split(',');
          if (keys != null &&
              rows.any((x) => keys.every((k) => x[k] == n[k]))) {
            continue;
          }
          rows.add({...?_defaults[table], ...n as R});
        }
      }
      s.outbox.add({...op, 't': table, 'filters': _filters});
      s.save();
      unawaited(s.sync());
      return [];
    }
    final out = [for (final x in rows.where(_match)) {...x}];
    if (_order != null) {
      out.sort((a, b) {
        final c = Comparable.compare(
            (a[_order] ?? 0) as Comparable, (b[_order] ?? 0) as Comparable);
        return _asc ? c : -c;
      });
    }
    if (_cols.contains('sessions(')) {
      for (final x in out) {
        x['sessions'] = [
          for (final e in s.data['sessions'] ?? <R>[])
            if (e['room_id'] == x['id']) e
        ];
      }
    }
    return out;
  }

  @override
  Future<T> then<T>(FutureOr<T> Function(List<R>) onValue,
          {Function? onError}) =>
      _run().then(onValue, onError: onError);
  @override
  Future<List<R>> catchError(Function onError, {bool Function(Object)? test}) =>
      _run().catchError(onError, test: test);
  @override
  Future<List<R>> whenComplete(FutureOr<void> Function() action) =>
      _run().whenComplete(action);
  @override
  Stream<List<R>> asStream() => _run().asStream();
  @override
  Future<List<R>> timeout(Duration d, {FutureOr<List<R>> Function()? onTimeout}) =>
      _run().timeout(d, onTimeout: onTimeout);
}
