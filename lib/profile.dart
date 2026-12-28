import 'store.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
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
    final rooms = await store.from('rooms').select().isFilter('deleted_at', null);
    final done = await store.from('sessions')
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

  Future<void> photo() async {
    try {
      final file = await ImagePicker()
          .pickImage(source: ImageSource.gallery, maxWidth: 400, imageQuality: 75);
      if (file == null) return;
      final path = '${db.auth.currentUser!.id}/avatar.jpg';
      final store = db.storage.from('avatars');
      await store.uploadBinary(path, await file.readAsBytes(),
          fileOptions:
              const FileOptions(upsert: true, contentType: 'image/jpeg'));
      await db.auth.updateUser(UserAttributes(
          data: {'avatar': '${store.getPublicUrl(path)}?v=${now()}'}));
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted) say(context, 'Sawirka lama keydin');
    }
  }

  Widget section(IconData icon, String title, Widget child) => Container(
        margin: const EdgeInsets.fromLTRB(12, 14, 12, 0),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
            color: const Color(0xFF07162B),
            border: Border.all(color: const Color(0xFF2DBE00)),
            borderRadius: BorderRadius.circular(20)),
        child: Column(children: [
          Stack(children: [
            Image.asset('assets/bar.png',
                width: double.infinity, height: 46, fit: BoxFit.fill),
            Positioned.fill(
              child: Padding(
                padding: const EdgeInsets.only(left: 16, bottom: 4),
                child: Row(children: [
                  Icon(icon, size: 20),
                  const SizedBox(width: 8),
                  Text(title,
                      style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.bold,
                          shadows: shade)),
                ]),
              ),
            ),
          ]),
          Padding(padding: const EdgeInsets.all(8), child: child),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final user = db.auth.currentUser;
    if (user == null) return const Login();
    final name = user.userMetadata?['name'] as String? ?? '';
    final avatar = user.userMetadata?['avatar'] as String?;
    void open(Widget page) =>
        Navigator.push(context, MaterialPageRoute(builder: (_) => page));
    return SafeArea(
      child: FutureBuilder(
        future: load(),
        builder: (context, s) {
          final (rooms, done) = s.data ?? (<Row_>[], <Row_>[]);
          return ListView(padding: const EdgeInsets.only(bottom: 20), children: [
            const SizedBox(height: 20),
            Center(
              child: GestureDetector(
                onTap: photo,
                child: SizedBox(
                  width: 220,
                  height: 205,
                  child: Stack(children: [
                    Positioned(
                      left: 45,
                      top: 52,
                      width: 130,
                      height: 130,
                      child: CircleAvatar(
                        backgroundColor: const Color(0xFF14A800),
                        foregroundImage:
                            avatar == null ? null : NetworkImage(avatar),
                        child: const Icon(Icons.person,
                            size: 72, color: Colors.white),
                      ),
                    ),
                    Image.asset('assets/crown.png', width: 220),
                  ]),
                ),
              ),
            ),
            const Text('Taabo si aad sawir u beddesho',
                textAlign: TextAlign.center, style: TextStyle(fontSize: 11)),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              const SizedBox(width: 40),
              Text(name.isEmpty ? 'Ku dar magacaaga' : name,
                  style: const TextStyle(
                      fontSize: 24, fontWeight: FontWeight.bold)),
              IconButton(
                  icon: const Icon(Icons.edit, color: green),
                  onPressed: () => editName(name)),
            ]),
            Text(user.email ?? '', textAlign: TextAlign.center),
            FutureBuilder(
              future: db.rpc('my_card', params: {'p_name': name}),
              builder: (context, c) => Center(
                child: TextButton.icon(
                  icon: const Icon(Icons.badge),
                  label: Text('ID: ${c.data ?? '...'}'),
                  onPressed: c.data == null
                      ? null
                      : () async {
                          await Clipboard.setData(
                              ClipboardData(text: '${c.data}'));
                          if (context.mounted) {
                            say(context, 'ID-ga waa la koobiyeeyay');
                          }
                        },
                ),
              ),
            ),
            if (s.hasError)
              const Center(child: Text('Xogta lama soo qaadi karo')),
            section(
                Icons.group,
                'Qolalkayga (${rooms.length})',
                Column(children: [
                  for (final r in rooms)
                    ListTile(
                      leading: Image.asset('assets/house.png', width: 52),
                      title: Text(r['name']),
                      trailing: const CircleAvatar(
                          radius: 14,
                          backgroundColor: green,
                          child: Icon(Icons.chevron_right,
                              color: Colors.white)),
                      onTap: () => open(ListPage(room: r)),
                    ),
                ])),
            section(
                Icons.history,
                'Taariikhda fadhiyada (${done.length})',
                Wrap(children: [
                  for (final x in done)
                    FractionallySizedBox(
                      widthFactor: .5,
                      child: Card(
                        color: const Color(0xFF0A1F33),
                        child: InkWell(
                          onTap: () => open(SessionPage(session: x)),
                          child: Padding(
                            padding: const EdgeInsets.all(10),
                            child: Column(children: [
                              const CircleAvatar(
                                  radius: 24,
                                  backgroundColor: Color(0xFF14A800),
                                  child: Icon(Icons.event_available,
                                      color: Colors.white)),
                              const SizedBox(height: 6),
                              Text(x['name'],
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis),
                              Text(
                                  DateTime.fromMillisecondsSinceEpoch(
                                          x['end_time'] ?? 0)
                                      .toString()
                                      .substring(0, 16),
                                  style: const TextStyle(fontSize: 11)),
                            ]),
                          ),
                        ),
                      ),
                    ),
                ])),
            const SizedBox(height: 14),
            Center(
              child: OutlinedButton.icon(
                  icon: const Icon(Icons.logout),
                  label: const Text('Ka bax'),
                  onPressed: () async {
                    await db.auth.signOut();
                    if (mounted) setState(() {});
                  }),
            ),
          ]);
        },
      ),
    );
  }
}
