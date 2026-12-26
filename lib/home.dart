import 'package:flutter/material.dart';
import 'menu.dart';

const green = Color(0xFF8BBF00), blue = Color(0xFF0A3FD1);
const red = Color(0xFFF2460D), brown = Color(0xFF9A5B45);

Widget img(String n, {double? w, double? h, BoxFit? fit}) =>
    Image.asset('assets/$n.png', width: w, height: h, fit: fit);

void soon(BuildContext c) => ScaffoldMessenger.of(c).showSnackBar(
    const SnackBar(content: Text('Qaybtan wejiga xiga ayay imaanaysaa')));

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int tab = 0;
  static const names = ['Home', 'Qolka', 'Tariikh', 'Settings'];
  @override
  Widget build(BuildContext context) => Scaffold(
        drawer: const SideMenu(),
        body: tab == 0 ? const Home() : Center(child: Text(names[tab])),
        bottomNavigationBar: NavigationBar(
          selectedIndex: tab,
          indicatorColor: green,
          backgroundColor: const Color(0xFF0B0E14),
          onDestinationSelected: (i) => setState(() => tab = i),
          destinations: [
            for (final (i, icon) in [
              Icons.home,
              Icons.meeting_room,
              Icons.bar_chart,
              Icons.settings
            ].indexed)
              NavigationDestination(icon: Icon(icon), label: names[i]),
          ],
        ),
      );
}

class Home extends StatelessWidget {
  const Home({super.key});

  Widget stat(IconData i, Color c, String t) => Expanded(
        child: Container(
          height: 120,
          margin: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: const Color(0xFF0B1B4D),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: green),
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            CircleAvatar(backgroundColor: c, child: Icon(i, color: Colors.white)),
            const Text('0',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
            Text(t,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 11)),
          ]),
        ),
      );

  Widget action(BuildContext c, IconData i, Color col, String t) =>
      FractionallySizedBox(
        widthFactor: .5,
        child: Padding(
          padding: const EdgeInsets.all(5),
          child: Material(
            color: col.withOpacity(.2),
            shape: RoundedRectangleBorder(
                side: BorderSide(color: col),
                borderRadius: BorderRadius.circular(16)),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 10),
              leading: Icon(i, color: col, size: 32),
              title: Text(t, style: const TextStyle(fontSize: 13)),
              onTap: () => soon(c),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => ListView(
        padding: EdgeInsets.zero,
        children: [
          SizedBox(
            height: 440,
            child: Stack(fit: StackFit.expand, children: [
              img('hero', fit: BoxFit.cover),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          img('logo', w: 70),
                          const SizedBox(width: 8),
                          const Text.rich(
                              TextSpan(text: 'Subac\n', children: [
                                TextSpan(
                                    text: 'Quran',
                                    style: TextStyle(color: green))
                              ]),
                              style: TextStyle(
                                  fontSize: 26,
                                  height: 1.1,
                                  fontWeight: FontWeight.bold)),
                          const Spacer(),
                          IconButton.filledTonal(
                              tooltip: 'Menu',
                              icon: const Icon(Icons.menu),
                              onPressed: () => Scaffold.of(context).openDrawer()),
                        ]),
                        const SizedBox(height: 40),
                        img('calligraphy', w: 180),
                        const Text('Qur’aan akhri,\nNoloshaada iftiimi',
                            style: TextStyle(
                                fontSize: 17, fontStyle: FontStyle.italic)),
                      ]),
                ),
              ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.all(10),
            child: Column(children: [
              Row(children: [
                stat(Icons.menu_book, blue, 'Wadarta\nQolalka'),
                stat(Icons.play_arrow, green, 'Fadhi Firfircoon'),
                stat(Icons.check, red, 'Fadhiyadii\nDhammaystiran'),
              ]),
              const Padding(
                padding: EdgeInsets.all(8),
                child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text('Ficillada Degdega ah',
                        style: TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold))),
              ),
              Wrap(children: [
                action(context, Icons.mosque, green, 'Samee Qol'),
                action(context, Icons.play_circle, red, 'Bilow Fadhi'),
                action(context, Icons.bar_chart, blue, 'Arag Statistikada'),
                action(context, Icons.groups, brown, 'Maaree Xubnaha'),
              ]),
              Container(
                margin: const EdgeInsets.all(5),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF12300A),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: green),
                ),
                child: Row(children: [
                  img('lantern', h: 80),
                  Expanded(
                    child: Column(children: [
                      const Text('“Qur’aanka waa hanuun,\nnaxariis iyo iftiin.”',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontStyle: FontStyle.italic)),
                      img('div_green', w: 180),
                    ]),
                  ),
                ]),
              ),
            ]),
          ),
        ],
      );
}
