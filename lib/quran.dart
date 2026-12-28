import 'dart:convert';
import 'dart:io';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'quran_index.dart';

const _fonts = 'https://raw.githubusercontent.com';

Future<File> qFile(String name) async {
  final d = await getApplicationDocumentsDirectory();
  await Directory('${d.path}/quran').create(recursive: true);
  return File('${d.path}/quran/$name');
}

/// Hal mar soo dejiya, kadib telefoonka ka akhriya.
final _busy = <String, Future<File>>{};
Future<File> fetch(String name, String url) => _busy[name] ??=
    _fetch(name, url).whenComplete(() { _busy.remove(name); });

Future<File> _fetch(String name, String url) async {
  final f = await qFile(name);
  if (await f.exists()) return f;
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 30);
  try {
    final req = await client.getUrl(Uri.parse(url));
    req.headers
      ..set(HttpHeaders.userAgentHeader, 'SubacQuran/3.0 (Android)')
      ..set(HttpHeaders.acceptHeader, '*/*');
    final res = await req.close();
    if (res.statusCode != 200) throw 'HTTP ${res.statusCode}';
    final tmp = File('${f.path}.tmp');
    await res.pipe(tmp.openWrite());
    return await tmp.rename(f.path);
  } catch (e) {
    throw '$name • ${Uri.parse(url).host}\n$e';
  } finally {
    client.close();
  }
}

String _fontUrl(int n) =>
    '$_fonts/quran/quran.com-frontend-next/production/public/fonts/quran/hafs/v2/ttf/p$n.ttf';
String _dataUrl(int n) =>
    'https://api.quran.com/api/v4/verses/by_page/$n?words=true&word_fields=code_v2,line_number&fields=text_uthmani&mushaf=1&per_page=50';

/// Socda xataa marka tab-ka Quraanka laga baxo.
final downloading = ValueNotifier<String?>(null);
final downloadError = ValueNotifier<bool>(false);

Future<void> downloadAll() async {
  if (downloading.value != null) return;
  downloadError.value = false;
  try {
    for (var n = 1; n <= 604; n++) {
      downloading.value = 'La soo dejinayaa $n / 604';
      // Kaydi oo keliya; xusuusta ha gelin.
      await fetch('p$n.ttf', _fontUrl(n));
      await fetch('v2_p$n.json', _dataUrl(n));
    }
  } catch (_) {
    downloadError.value = true;
  }
  downloading.value = null;
}

final _loaded = <String>{};
Future<void> font(String family, String file, String url) async {
  if (_loaded.contains(family)) return;
  final bytes = await (await fetch(file, url)).readAsBytes();
  await (FontLoader(family)
        ..addFont(Future.value(ByteData.sublistView(bytes))))
      .load();
  _loaded.add(family);
}

Future<List<dynamic>> ensurePage(int n) async {
  await font('bsml', 'bsml.ttf',
      '$_fonts/zonetecde/mushaf-layout/d826d1b6640483ae02707a050774e6b0665ffce2/fonts/QPC2/QPC2BSML.ttf');
  await font('surahs', 'surahs.ttf',
      '$_fonts/zonetecde/mushaf-layout/d826d1b6640483ae02707a050774e6b0665ffce2/fonts/Surahs.ttf');
  await font('p$n', 'p$n.ttf', _fontUrl(n));
  final f = await fetch('v2_p$n.json', _dataUrl(n));
  return jsonDecode(await f.readAsString())['verses'] as List;
}

class QuranTab extends StatefulWidget {
  const QuranTab({super.key, required this.onBack});
  final VoidCallback onBack;
  @override
  State<QuranTab> createState() => _QuranTabState();
}

class _QuranTabState extends State<QuranTab> {
  PageController? pages;
  QIndex? index;
  int page = 1;
  int? mark;

  @override
  void initState() {
    super.initState();
    open();
  }

  Future<void> open() async {
    index = await QIndex.load();
    try {
      final s = jsonDecode(await (await qFile('state.json')).readAsString());
      page = s['page'];
      mark = s['mark'];
    } catch (_) {}
    if (mounted) {
      setState(() => pages = PageController(initialPage: page - 1));
    }
  }

  Future<void> save() async => (await qFile('state.json'))
      .writeAsString(jsonEncode({'page': page, 'mark': mark}));

  void go(int p) => pages!.jumpToPage(p.clamp(1, 604) - 1);

  Future<void> menu(String v) async {
    if (v == 'index') {
      final p = await Navigator.push<int>(
          context, MaterialPageRoute(builder: (_) => IndexPage(index!)));
      if (p != null) go(p);
    } else if (v == 'mark') {
      setState(() => mark = page);
      await save();
    } else if (v == 'goto' && mark != null) {
      go(mark!);
    } else if (v == 'all') {
      downloadAll();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (pages == null) return const Center(child: CircularProgressIndicator());
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: ColoredBox(
      color: const Color(0xFFF7F2E7),
      child: SafeArea(
        child: Column(children: [
          Row(children: [
            PopupMenuButton<String>(
              iconColor: Colors.black,
              onSelected: menu,
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'index', child: Text('فهرس')),
                PopupMenuItem(value: 'mark', child: Text('Calaamadee boggan')),
                PopupMenuItem(value: 'goto', child: Text('Tag calaamadda')),
                PopupMenuItem(value: 'all', child: Text('Soo deji dhammaan')),
              ],
            ),
            Expanded(
                child: Text(
                    '$page${mark == page ? '  🔖' : ''}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        color: Colors.black, fontWeight: FontWeight.bold))),
            IconButton(
                tooltip: 'Ku noqo',
                onPressed: widget.onBack,
                icon: const Icon(Icons.arrow_forward, color: Colors.black)),
          ]),
          ValueListenableBuilder<String?>(
              valueListenable: downloading,
              builder: (_, v, __) => v == null
                  ? const SizedBox.shrink()
                  : Text(v, style: const TextStyle(color: Colors.black))),
          ValueListenableBuilder<bool>(
              valueListenable: downloadError,
              builder: (_, failed, __) => failed
                  ? const Text('Way kala go’day. ⋮ → Soo deji dhammaan',
                      style: TextStyle(color: Colors.red))
                  : const SizedBox.shrink()),
          Expanded(
            child: PageView.builder(
              controller: pages,
              reverse: true,
              itemCount: 604,
              onPageChanged: (i) {
                setState(() => page = i + 1);
                save();
              },
              itemBuilder: (_, i) => MushafPage(i + 1, index!, key: ValueKey(i)),
            ),
          ),
        ]),
      ),
    ));
  }
}

class MushafPage extends StatefulWidget {
  const MushafPage(this.n, this.index, {super.key});
  final int n;
  final QIndex index;
  @override
  State<MushafPage> createState() => _MushafPageState();
}

class _MushafPageState extends State<MushafPage> {
  late Future<List<dynamic>> data = ensurePage(widget.n);
  String? selected; // "surah:ayah"
  final taps = <String, LongPressGestureRecognizer>{};

  @override
  void dispose() {
    for (final t in taps.values) {
      t.dispose();
    }
    super.dispose();
  }

  LongPressGestureRecognizer tap(String key) => taps.putIfAbsent(
      key,
      () => LongPressGestureRecognizer()
        ..onLongPress = () {
          HapticFeedback.selectionClick();
          setState(() => selected = key);
        });

  Future<void> copy(List<dynamic> verses) async {
    final v = verses.firstWhere((v) => v['verse_key'] == selected);
    await Clipboard.setData(
        ClipboardData(text: '${v['text_uthmani']} [$selected]'));
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Waa la koobiyeeyay')));
    }
  }

  Widget frame(int surah) => Container(
        width: 520,
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [
              Color(0xFF29B6D8),
              Color(0xFFE86AA6),
              Color(0xFF29B6D8)
            ]),
            border: Border.all(color: const Color(0xFFC9A227), width: 3)),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 70),
          color: const Color(0xFFF7F2E7),
          alignment: Alignment.center,
          child: Text('$surah'.padLeft(3, '0'),
              style: const TextStyle(
                  fontFamily: 'surahs', fontSize: 34, color: Colors.black)),
        ),
      );

  Widget page(List<dynamic> verses) {
    final count = widget.n <= 2 ? 8 : 15;
    final lines = <int, List<InlineSpan>>{};
    final extra = <int, Widget>{};
    Widget basmala() => const Text('ﭑﭒﭓ',
        style:
            TextStyle(fontFamily: 'bsml', fontSize: 30, color: Colors.black));
    var last = 0, lastSurah = 0;
    for (final v in verses) {
      final key = v['verse_key'] as String;
      final surah = int.parse(key.split(':').first);
      for (final w in v['words'] as List) {
        if (w['page_number'] != null && w['page_number'] != widget.n) continue;
        final line = w['line_number'] as int;
        if (key.endsWith(':1') && w['position'] == 1) {
          if (surah != 1 && surah != 9) {
            if (line > 1) extra[line - 1] = basmala();
            if (line > 2) extra[line - 2] = frame(surah);
          } else if (line > 1) {
            extra[line - 1] = frame(surah);
          }
        }
        lines.putIfAbsent(line, () => []).add(TextSpan(
            text: w['code_v2'] as String,
            recognizer: tap(key),
            style: selected == key
                ? const TextStyle(backgroundColor: Color(0x5529B6D8))
                : null));
        if (line > last) last = line;
        lastSurah = surah;
      }
    }
    // Madaxa suuradda xigta oo ku dhaca hoosta boggan.
    if (widget.n > 2 && last < count && lastSurah < 114) {
      extra[last + 1] = frame(lastSurah + 1);
      if (last + 2 <= count && lastSurah + 1 != 9) extra[last + 2] = basmala();
    }
    return FittedBox(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 1; i <= count; i++)
          if (lines[i] != null)
            Text.rich(TextSpan(children: lines[i]),
                textDirection: TextDirection.rtl,
                softWrap: false,
                style: TextStyle(
                    fontFamily: 'p${widget.n}',
                    fontSize: 30,
                    height: 1.8,
                    color: Colors.black))
          else if (extra[i] != null)
            extra[i]!,
      ]),
    );
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
        future: data,
        builder: (context, s) {
          if (s.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Text('Bogga lama soo dejin karin',
                      style: TextStyle(color: Colors.black, fontSize: 18)),
                  const SizedBox(height: 8),
                  SelectableText('${s.error}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.black54)),
                  const SizedBox(height: 12),
                  FilledButton(
                      onPressed: () => setState(() {
                            data = ensurePage(widget.n);
                          }),
                      child: const Text('Isku day')),
                ]),
              ),
            );
          }
          if (!s.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final first = s.data!.first;
          final surah = int.parse(first['verse_key'].split(':').first);
          return Column(children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                        'Juz ${first['juz_number']}, Xizib ${first['hizb_number']}',
                        style: const TextStyle(color: Colors.black54)),
                    Text(widget.index.surahs[surah - 1].$1,
                        style: const TextStyle(color: Colors.black54)),
                  ]),
            ),
            Expanded(
              child: Padding(
                  padding: const EdgeInsets.all(10), child: page(s.data!)),
            ),
            if (selected != null)
              Material(
                color: const Color(0xFF0D1B12),
                child: Row(children: [
                  const SizedBox(width: 16),
                  Expanded(
                      child: Text('Aayad $selected',
                          style: const TextStyle(color: Colors.white))),
                  TextButton.icon(
                      icon: const Icon(Icons.copy),
                      label: const Text('Copy'),
                      onPressed: () => copy(s.data!)),
                  IconButton(
                      icon: const Icon(Icons.close, color: Colors.white),
                      onPressed: () => setState(() => selected = null)),
                ]),
              ),
          ]);
        },
      );
}
