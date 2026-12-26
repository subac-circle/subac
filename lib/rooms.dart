import 'dart:math';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'home.dart';
import 'more.dart';
import 'session.dart';

SupabaseClient get db => Supabase.instance.client;

String uuid() {
  final r = Random.secure();
  final b = List.generate(16, (_) => r.nextInt(256));
  b[6] = (b[6] & 15) | 64;
  b[8] = (b[8] & 63) | 128;
  final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
}

int now() => DateTime.now().millisecondsSinceEpoch;

void say(BuildContext c, Object m) => ScaffoldMessenger.of(c)
    .showSnackBar(SnackBar(content: Text('$m')));

const types = {
  'group': 'Koox',
  'solo': 'Keli',
  'listeningGroup': 'Koox dhegeysi',
  'competition': 'Tartan',
};

class RoomsPage extends StatelessWidget {
  const RoomsPage({super.key});
  @override
  Widget build(BuildContext context) => StreamBuilder(
        stream: db.auth.onAuthStateChange,
        builder: (context, _) =>
            db.auth.currentUser == null ? const Login() : const ListPage(),
      );
}

class Login extends StatefulWidget {
  const Login({super.key});
  @override
  State<Login> createState() => _LoginState();
}

class _LoginState extends State<Login> {
  final email = TextEditingController(), pass = TextEditingController();
  bool busy = false;

  Future<void> go(bool signUp) async {
    setState(() => busy = true);
    try {
      if (signUp) {
        final r = await db.auth
            .signUp(email: email.text.trim(), password: pass.text);
        if (r.session == null && mounted) {
          say(context, 'Email-kaaga ka xaqiiji, kadib gal');
        }
      } else {
        await db.auth.signInWithPassword(
            email: email.text.trim(), password: pass.text);
      }
    } catch (e) {
      if (mounted) say(context, e);
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        child: ListView(padding: const EdgeInsets.all(24), children: [
          Center(child: img('logo', w: 110)),
          TextField(
              controller: email,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Email')),
          TextField(
              controller: pass,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Password')),
          const SizedBox(height: 16),
          FilledButton(
              onPressed: busy ? null : () => go(false),
              child: const Text('Gal')),
          TextButton(
              onPressed: busy ? null : () => go(true),
              child: const Text('Iska diiwaan geli')),
        ]),
      );
}

/// Liiska qolalka (room == null) ama fadhiyada qolka.
class ListPage extends StatefulWidget {
  const ListPage({super.key, this.room});
  final Map<String, dynamic>? room;
  @override
  State<ListPage> createState() => _ListPageState();
}

class _ListPageState extends State<ListPage> {
  late Future<List<Map<String, dynamic>>> rows = load();
  bool get isRooms => widget.room == null;

  Future<List<Map<String, dynamic>>> load() async {
    var q = db
        .from(isRooms ? 'rooms' : 'sessions')
        .select(isRooms ? '*, sessions(id, deleted_at)' : '*');
    if (!isRooms) q = q.eq('room_id', widget.room!['id']);
    return q.isFilter('deleted_at', null).order('created_at');
  }

  Future<void> create() async {
    final name = TextEditingController();
    var type = 'group';
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: Text(isRooms ? 'Samee Qol' : 'Samee Fadhi'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
                controller: name,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Magaca')),
            if (!isRooms)
              DropdownButton<String>(
                value: type,
                isExpanded: true,
                items: [
                  for (final e in types.entries)
                    DropdownMenuItem(value: e.key, child: Text(e.value))
                ],
                onChanged: (v) => set(() => type = v!),
              ),
          ]),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(c),
                child: const Text('Ka noqo')),
            FilledButton(
                onPressed: () => Navigator.pop(c, true),
                child: const Text('Samee')),
          ],
        ),
      ),
    );
    if (ok != true || name.text.trim().isEmpty) return;
    try {
      final t = now();
      await db.from(isRooms ? 'rooms' : 'sessions').insert({
        'id': uuid(),
        'name': name.text.trim(),
        'created_at': t,
        'updated_at': t,
        if (!isRooms) 'room_id': widget.room!['id'],
        if (!isRooms) 'type': type,
      });
      if (mounted) {
        setState(() {
          rows = load();
        });
      }
    } catch (e) {
      if (mounted) say(context, e);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: Text(isRooms ? 'Qolalka' : widget.room!['name']),
          actions: [
            if (!isRooms)
              IconButton(
                  tooltip: 'Xubnaha',
                  icon: const Icon(Icons.group_add),
                  onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => MembersPage(room: widget.room!)))),
            if (isRooms)
              IconButton(
                  tooltip: 'Categories',
                  icon: const Icon(Icons.category),
                  onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const CategoriesPage()))),
            if (isRooms)
              IconButton(
                  tooltip: 'Ka bax',
                  icon: const Icon(Icons.logout),
                  onPressed: () => db.auth.signOut()),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: create,
          backgroundColor: green,
          icon: const Icon(Icons.add),
          label: Text(isRooms ? 'Samee Qol' : 'Samee Fadhi'),
        ),
        body: FutureBuilder(
          future: rows,
          builder: (context, s) {
            if (s.hasError) {
              return const Center(
                  child: Text('Xogta lama soo qaadi karo. Mar kale isku day.'));
            }
            if (!s.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            if (s.data!.isEmpty) {
              return Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  img(isRooms ? 'logo' : 'lantern', h: 170),
                  const SizedBox(height: 16),
                  Text(isRooms ? 'Weli qol ma jiro' : 'Weli fadhi ma jiro',
                      style: const TextStyle(
                          fontSize: 20, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  Text(isRooms
                      ? 'Taabo "Samee Qol" si aad u bilowdo'
                      : 'Taabo "Samee Fadhi" si aad u bilowdo'),
                ]),
              );
            }
            Future<void> open(Map<String, dynamic> x) async {
              await Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => isRooms
                          ? ListPage(room: x)
                          : SessionPage(session: x)));
              if (mounted) {
                setState(() {
                  rows = load();
                });
              }
            }

            return ListView(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 90),
                children: [
                  for (final x in s.data!)
                    Card(
                      color: const Color(0xFF0A0E14),
                      shape: RoundedRectangleBorder(
                          side: const BorderSide(color: green),
                          borderRadius: BorderRadius.circular(16)),
                      child: ListTile(
                        leading: Icon(isRooms ? Icons.mosque : Icons.menu_book,
                            color: green, size: 30),
                        title: Text(x['name']),
                        subtitle: isRooms
                            ? null
                            : Text(types[x['type']] ?? x['type']),
                        trailing: Container(
                          padding: const EdgeInsets.fromLTRB(14, 3, 6, 3),
                          decoration: BoxDecoration(
                              border: Border.all(color: green, width: 2),
                              borderRadius: BorderRadius.circular(20)),
                          child:
                              Row(mainAxisSize: MainAxisSize.min, children: [
                            if (isRooms)
                              Text(
                                  '${(x['sessions'] as List).where((e) => e['deleted_at'] == null).length}',
                                  style: const TextStyle(
                                      color: green,
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold)),
                            const Icon(Icons.chevron_right),
                          ]),
                        ),
                        onTap: () => open(x),
                      ),
                    ),
                ]);
          },
        ),
      );
}
