import 'store.dart';
import 'package:flutter/material.dart';
import 'menu.dart';
import 'profile.dart';
import 'quran.dart';
import 'extra.dart';
import 'rooms.dart';
import 'sessions.dart';
import 'stats.dart';

const shade = [Shadow(color: Colors.black, blurRadius: 8)];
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
  int tab = 0, last = 0;
  static const names = ['Home', 'Qolka', 'Quran', 'Profile'];
  @override
  Widget build(BuildContext context) => PopScope(
        canPop: tab != 2,
        onPopInvokedWithResult: (popped, _) {
          if (!popped) setState(() => tab = last);
        },
        child: Scaffold(
        drawer: const SideMenu(),
        body: tab == 0
            ? Home(openRooms: () => setState(() => tab = 1))
            : tab == 1
                ? const RoomsPage()
                : tab == 2
                    ? QuranTab(onBack: () => setState(() => tab = last))
                    : const ProfilePage(),
        bottomNavigationBar: tab == 2 ? null : NavigationBar(
          selectedIndex: tab,
          height: 66,
          indicatorColor: green,
          backgroundColor: const Color(0xFF0B0E14),
          onDestinationSelected: (i) => setState(() {
            last = tab;
            tab = i;
          }),
          destinations: [
            for (final (i, icon) in [
              Icons.home,
              Icons.meeting_room,
              Icons.menu_book,
              Icons.person
            ].indexed)
              NavigationDestination(icon: Icon(icon), label: names[i]),
          ],
        ),
      ));
}

class Home extends StatelessWidget {
  const Home({super.key, required this.openRooms});
  final VoidCallback openRooms;

  Future<int> count(String t) async {
    try {
      if (db.auth.currentUser == null) return 0;
      final rooms = t.startsWith('Wadarta');
      var q = store.from(rooms ? 'rooms' : 'sessions')
          .select('id')
          .isFilter('deleted_at', null);
      if (!rooms) {
        q = q.inFilter(
            'status',
            t.contains('Firfircoon')
                ? ['running', 'paused']
                : ['completed']);
      }
      return (await q).length;
    } catch (_) {
      return 0;
    }
  }

  Widget stat(IconData i, Color c, String t, VoidCallback tap) => Expanded(
        child: GestureDetector(
          onTap: tap,
          child: Container(
          height: 108,
          margin: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: c == green
                ? const Color(0xFF0D100C)
                : const Color(0xFF0B1B4D),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: green),
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            CircleAvatar(backgroundColor: c, child: Icon(i, color: Colors.white)),
            FutureBuilder<int>(
                future: count(t),
                builder: (_, s) => Text('${s.data ?? 0}',
                    style: const TextStyle(
                        fontSize: 22, fontWeight: FontWeight.bold))),
            Text(t,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 11)),
          ]),
        ),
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
              horizontalTitleGap: 8,
              title: Text(t.replaceFirst(' ', '\n'),
                  style: const TextStyle(
                      fontSize: 13, fontWeight: FontWeight.bold)),
              trailing: CircleAvatar(
                  radius: 10,
                  backgroundColor: col,
                  child: const Icon(Icons.chevron_right,
                      size: 16, color: Colors.white)),
              onTap: () => t == 'Samee Qol' || t == 'Bilow Fadhi'
                  ? () {
                      createRoomRequested = t == 'Samee Qol';
                      openRooms();
                    }()
                  : t == 'Arag Statistikada'
                      ? Navigator.push(c,
                          MaterialPageRoute(builder: (_) => const StatsPage()))
                      : Navigator.push(c,
                          MaterialPageRoute(
                              builder: (_) => const AllMembersPage())),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => ListView(
        padding: EdgeInsets.zero,
        children: [
          SizedBox(
            height: 410,
            child: Stack(fit: StackFit.expand, children: [
              Image.asset('assets/hero.png',
                  fit: BoxFit.cover, alignment: Alignment.topCenter),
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
                        const Padding(
                          padding: EdgeInsets.only(left: 78),
                          child: Text('Ku dhowow barashada Qur’an',
                              style: TextStyle(
                                  fontSize: 11,
                                  fontStyle: FontStyle.italic,
                                  shadows: shade)),
                        ),
                        const SizedBox(height: 32),
                        Padding(
                          padding: const EdgeInsets.only(left: 24),
                          child: img('calligraphy', w: 125),
                        ),
                        const SizedBox(height: 8),
                        const Text('Qur’aan akhri,\nNoloshaada iftiimi',
                            style: TextStyle(
                                fontSize: 16,
                                fontStyle: FontStyle.italic,
                                shadows: shade)),
                      ]),
                ),
              ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.all(10),
            child: Column(children: [
              Row(children: [
                stat(Icons.menu_book, blue, 'Wadarta\nQolalka', openRooms),
                stat(Icons.play_arrow, green, 'Fadhi Firfircoon',
                    () => openRunning(context)),
                stat(
                    Icons.check,
                    red,
                    'Fadhiyadii\nDhammaystiran',
                    () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const SessionsPage()))),
              ]),
              const Padding(
                padding: EdgeInsets.all(8),
                child: Row(children: [
                  SizedBox(
                      width: 5,
                      height: 22,
                      child: ColoredBox(color: green)),
                  SizedBox(width: 10),
                  Text('Ficillada Degdega ah',
                      style: TextStyle(
                          fontSize: 17, fontWeight: FontWeight.bold)),
                  SizedBox(width: 12),
                  Expanded(child: Divider()),
                ]),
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
