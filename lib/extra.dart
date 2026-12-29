import 'package:flutter/material.dart';
import 'home.dart';
import 'rooms.dart';
import 'session.dart';
import 'store.dart';

/// Dooro qolka aad xubnihiisa maamulayso.
class AllMembersPage extends StatelessWidget {
  const AllMembersPage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Dooro qol')),
        body: db.auth.currentUser == null
            ? const Center(child: Text('Marka hore gal (Qolka)'))
            : FutureBuilder(
                future: store
                    .from('rooms')
                    .select()
                    .isFilter('deleted_at', null)
                    .order('created_at'),
                builder: (context, s) => ListView(children: [
                  if (s.data?.isEmpty ?? false)
                    const ListTile(title: Text('Weli qol ma jiro')),
                  for (final r in s.data ?? <Row_>[])
                    ListTile(
                      leading: const Icon(Icons.groups, color: green),
                      title: Text(r['name']),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.push(context,
                          MaterialPageRoute(
                              builder: (_) => MembersPage(room: r))),
                    ),
                ]),
              ),
      );
}

class AboutPage extends StatelessWidget {
  const AboutPage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('About')),
        body: ListView(padding: const EdgeInsets.all(24), children: [
          Center(child: img('logo', w: 120)),
          const Text(
              'Subac Quran 3.0\nKu dhowow barashada Qur’an\n\n'
              'Font-yada QPC V2: Quran.com / KFGQPC\n'
              'Xogta bogagga: Quran.com',
              textAlign: TextAlign.center),
        ]),
      );
}
