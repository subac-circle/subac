import 'package:flutter/material.dart';
import 'home.dart';

class SideMenu extends StatelessWidget {
  const SideMenu({super.key});

  Widget item(BuildContext c, IconData i, Color col, String t) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
        child: Material(
          color: col.withOpacity(.2),
          shape: RoundedRectangleBorder(
              side: BorderSide(color: col),
              borderRadius: BorderRadius.circular(16)),
          child: ListTile(
            leading: Icon(i, color: col),
            title: Text(t),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              soon(c);
              Navigator.pop(c);
            },
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => Drawer(
        child: Stack(fit: StackFit.expand, children: [
          img('menu_bg', fit: BoxFit.cover),
          Align(
              alignment: Alignment.bottomCenter,
              child: img('menu_bottom', fit: BoxFit.fitWidth)),
          Align(alignment: Alignment.topCenter, child: img('arch')),
          SafeArea(
            child: ListView(
              padding: const EdgeInsets.only(top: 24, bottom: 130),
              children: [
                Center(child: img('logo', w: 100)),
                const Text('Subac Quran',
                    textAlign: TextAlign.center,
                    style:
                        TextStyle(fontSize: 30, fontWeight: FontWeight.bold)),
                Center(child: img('div_gold', w: 190)),
                const Text('Ku dhowow barashada Qur’an',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontStyle: FontStyle.italic)),
                const SizedBox(height: 14),
                item(context, Icons.groups, green, 'Members'),
                item(context, Icons.info, blue, 'About'),
                item(context, Icons.settings, green, 'Settings'),
                item(context, Icons.login, brown, 'Sign Up / Sign In'),
              ],
            ),
          ),
        ]),
      );
}
