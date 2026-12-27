import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'home.dart';
import 'rooms.dart';
import 'session.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});
  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  Future<(List<Row_>, List<Row_>)> load() async {
    final rooms = await db.from('rooms').select().isFilter('deleted_at', null);
    final done = await db
        .from('sessions')
        .select()
        .eq('status', 'completed')
        .isFilter('deleted_at', null)
        .order('end_time');
    return (rooms, done);
  }

  Future<void> editName(String old) async {
    final c = TextEditingController(text: old);
    final ok = await showDialog<bool>(
        context: context,
        builder: (d) => AlertDialog(
              title: const Text('Magacaaga'),
              content: TextField(controller: c, autofocus: true),
              actions: [
                FilledButton(
                    onPressed: () => Navigator.pop(d, true),
                    child: const Text('Keydi')),
              ],
            ));
    if (ok != true) return;
    try {
      await db.auth
          .updateUser(UserAttributes(data: {'name': c.text.trim()}));
    } catch (_) {
      if (mounted) say(context, 'Magaca lama keydin');
    }
    if (mounted) setState(() {});
  }

  Widget title(String t) => Padding(
      padding: const EdgeInsets.all(16),
      child: Text(t,
          style: const TextStyle(
              color: green, fontSize: 17, fontWeight: FontWeight.bold)));

  @override
  Widget build(BuildContext context) {
    final user = db.auth.currentUser;
    if (user == null) return const Login();
    final name = user.userMetadata?['name'] as String? ?? '';
    return SafeArea(
      child: FutureBuilder(
        future: load(),
        builder: (context, s) {
          final (rooms, done) = s.data ?? (<Row_>[], <Row_>[]);
          return ListView(children: [
            const SizedBox(height: 16),
            const CircleAvatar(
                radius: 40,
                backgroundColor: green,
                child: Icon(Icons.person, size: 48, color: Colors.white)),
            ListTile(
              title: Text(name.isEmpty ? 'Ku dar magacaaga' : name,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 22)),
              subtitle: Text(user.email ?? '', textAlign: TextAlign.center),
              trailing: IconButton(
                  icon: const Icon(Icons.edit),
                  onPressed: () => editName(name)),
            ),
            if (s.hasError)
              const Center(child: Text('Xogta lama soo qaadi karo')),
            title('Qolalkayga (${rooms.length})'),
            for (final r in rooms)
              ListTile(
                leading: const Icon(Icons.mosque, color: green),
                title: Text(r['name']),
                onTap: () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => ListPage(room: r))),
              ),
            title('Taariikhda fadhiyada (${done.length})'),
            for (final x in done)
              ListTile(
                leading: const Icon(Icons.history, color: green),
                title: Text(x['name']),
                subtitle: Text(
                    DateTime.fromMillisecondsSinceEpoch(x['end_time'] ?? 0)
                        .toString()
                        .substring(0, 16)),
                onTap: () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => SessionPage(session: x))),
              ),
            TextButton.icon(
                icon: const Icon(Icons.logout),
                label: const Text('Ka bax'),
                onPressed: () async {
                  await db.auth.signOut();
                  if (mounted) setState(() {});
                }),
          ]);
        },
      ),
    );
  }
}
