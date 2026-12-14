import 'dart:async';
import 'dart:convert';
import 'dart:math' as m;
import 'package:adhan_dart/adhan_dart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:geolocator/geolocator.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

const bg = Color(0xFF0A0610);
const cardC = Color(0xFF1B1024);
const plum = Color(0xFF7B1FA2);
const rose = Color(0xFFC2185B);
const grad = LinearGradient(
    colors: [plum, rose], begin: Alignment.topRight, end: Alignment.bottomLeft);

void main() => runApp(const App());

class App extends StatelessWidget {
  const App({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'صلاتي',
        theme: ThemeData.dark(useMaterial3: true).copyWith(
          scaffoldBackgroundColor: bg,
          colorScheme: const ColorScheme.dark(primary: rose, surface: bg),
          appBarTheme: const AppBarTheme(
              backgroundColor: bg, centerTitle: true, elevation: 0),
          navigationBarTheme: const NavigationBarThemeData(
              backgroundColor: cardC, indicatorColor: plum),
        ),
        builder: (c, w) => Directionality(
            textDirection: TextDirection.rtl, child: w ?? const SizedBox()),
        home: const Home(),
      );
}

final lastRead = ValueNotifier<String?>(null);
Future<void> setLast(String name, int n) async {
  lastRead.value = '$name|$n';
  (await SharedPreferences.getInstance()).setString('last', '$name|$n');
}

String fmtT(DateTime d) {
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  return '$h:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'ص' : 'م'}';
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  int i = 0; // 0 رئيسية, 1 مواقيت, 2 قبلة, 3 قرآن, 4 أذكار, 5 مسبحة
  static const titles = ['الرئيسية', 'مواقيت الصلاة', 'اتجاه القبلة', 'القرآن الكريم', 'أذكار', 'السبحة'];

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) => lastRead.value = p.getString('last'));
  }

  void go(int v) => setState(() => i = v);

  Widget nav(IconData ic, int idx) => Expanded(
      child: InkWell(
          onTap: () => go(idx),
          child: Icon(ic, size: 28, color: i == idx ? const Color(0xFFD65CFF) : Colors.white54)));

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
            child: Column(children: [
          Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
              child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(titles[i],
                      style: const TextStyle(
                          fontSize: 26, fontWeight: FontWeight.bold, color: Color(0xFFB04CE0))))),
          Expanded(
              child: IndexedStack(index: i, children: [
            HomePage(go),
            const PrayerPage(),
            const QiblaPage(),
            const QuranPage(),
            const AdhkarPage(),
            const TasbeehPage(),
          ])),
        ])),
        bottomNavigationBar: Container(
          height: 74,
          decoration: const BoxDecoration(
              color: cardC, borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
          child: Row(children: [
            nav(Icons.menu_book, 3),
            nav(Icons.access_time, 1),
            Expanded(
                child: Transform.translate(
                    offset: const Offset(0, -18),
                    child: GestureDetector(
                        onTap: () => go(0),
                        child: Container(
                            width: 62,
                            height: 62,
                            decoration: const BoxDecoration(shape: BoxShape.circle, gradient: grad),
                            child: const Icon(Icons.home_rounded, size: 32))))),
            nav(Icons.explore, 2),
            nav(Icons.touch_app, 5),
          ]),
        ),
      );
}

class HomePage extends StatefulWidget {
  final void Function(int) go;
  const HomePage(this.go, {super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  Timer? t;
  @override
  void initState() {
    super.initState();
    t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    t?.cancel();
    super.dispose();
  }

  Widget sec(String title, IconData ic, int target, {double h = 130}) => GestureDetector(
        onTap: () => widget.go(target),
        child: Container(
          height: h,
          decoration: BoxDecoration(
              gradient: const LinearGradient(
                  colors: [Color(0xFF2A1238), Color(0xFF6A1B8F)],
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft),
              borderRadius: BorderRadius.circular(22)),
          child: Stack(children: [
            PositionedDirectional(
                end: 16, top: 14, child: Icon(ic, size: h > 120 ? 54 : 44, color: Colors.pinkAccent)),
            Align(
                alignment: AlignmentDirectional.bottomEnd,
                child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(title,
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)))),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    const days = ['الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];
    HijriCalendar.setLocal('ar');
    final h = HijriCalendar.now();
    return ListView(padding: const EdgeInsets.all(16), children: [
      Container(
        height: 210,
        decoration: BoxDecoration(gradient: grad, borderRadius: BorderRadius.circular(26)),
        clipBehavior: Clip.antiAlias,
        child: Stack(children: [
          const Positioned(
              left: -20, bottom: -25, child: Icon(Icons.mosque, size: 190, color: Colors.white12)),
          Positioned(
              right: 18, top: 14, child: Icon(Icons.nightlight_round, size: 34, color: Colors.white70)),
          Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text(days[now.weekday - 1], style: const TextStyle(fontSize: 26)),
            Text(fmtT(now), style: const TextStyle(fontSize: 54, fontWeight: FontWeight.bold)),
          ]),
          Positioned(
              left: 18,
              bottom: 16,
              child: Text('${h.hDay} ${h.longMonthName} ${h.hYear} هـ',
                  style: const TextStyle(fontSize: 15))),
          PositionedDirectional(
              end: 18,
              bottom: 14,
              child: ValueListenableBuilder<String?>(
                  valueListenable: lastRead,
                  builder: (c, v, _) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Text('آخر قراءة', style: TextStyle(fontSize: 13, color: Colors.white70)),
                        Text(v == null ? 'ابدأ القراءة' : 'سورة ${v.split('|')[0]}',
                            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                      ]))),
        ]),
      ),
      const SizedBox(height: 22),
      const Text('الأقسام الرئيسية', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
      const SizedBox(height: 12),
      sec('القرآن الكريم', Icons.menu_book, 3, h: 120),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(child: sec('أذكار', Icons.auto_stories, 4, h: 110)),
        const SizedBox(width: 12),
        Expanded(child: sec('السبحة', Icons.touch_app, 5, h: 110)),
      ]),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(child: sec('مواقيت الصلاة', Icons.access_time, 1, h: 110)),
        const SizedBox(width: 12),
        Expanded(child: sec('اتجاه القبلة', Icons.explore, 2, h: 110)),
      ]),
    ]);
  }
}

// ---------- الموقع ----------
Future<(double, double)?> getLoc() async {
  final p = await SharedPreferences.getInstance();
  try {
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.denied ||
        perm == LocationPermission.deniedForever) throw 'denied';
    final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.low, timeLimit: Duration(seconds: 15)));
    await p.setDouble('lat', pos.latitude);
    await p.setDouble('lng', pos.longitude);
    return (pos.latitude, pos.longitude);
  } catch (_) {
    final a = p.getDouble('lat'), b = p.getDouble('lng');
    return (a != null && b != null) ? (a, b) : null;
  }
}

Widget gradCard(Widget child) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
        gradient: grad, borderRadius: BorderRadius.circular(24)),
    child: child);

Widget msg(String t, VoidCallback f) => Center(
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      Padding(
          padding: const EdgeInsets.all(24),
          child: Text(t, textAlign: TextAlign.center)),
      FilledButton(onPressed: f, child: const Text('إعادة المحاولة')),
    ]));

// ---------- المواقيت ----------
class PrayerPage extends StatefulWidget {
  const PrayerPage({super.key});
  @override
  State<PrayerPage> createState() => _PrayerPageState();
}

class _PrayerPageState extends State<PrayerPage> {
  List<(String, DateTime)>? times;
  DateTime? tomorrowFajr;
  bool failed = false;
  Timer? t;

  @override
  void initState() {
    super.initState();
    load();
    t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    t?.cancel();
    super.dispose();
  }

  Future<void> load() async {
    setState(() => failed = false);
    final l = await getLoc();
    if (l == null) {
      setState(() => failed = true);
      return;
    }
    final c = Coordinates(l.$1, l.$2);
    final params = CalculationMethodParameters.egyptian();
    PrayerTimes pt(DateTime d) => PrayerTimes(
        coordinates: c, date: d, calculationParameters: params, precision: true);
    final now = DateTime.now();
    final a = pt(now);
    final b = pt(now.add(const Duration(days: 1)));
    setState(() {
      times = [
        ('الفجر', a.fajr.toLocal()),
        ('الشروق', a.sunrise.toLocal()),
        ('الظهر', a.dhuhr.toLocal()),
        ('العصر', a.asr.toLocal()),
        ('المغرب', a.maghrib.toLocal()),
        ('العشاء', a.isha.toLocal()),
      ];
      tomorrowFajr = b.fajr.toLocal();
    });
  }

  String fmt(DateTime d) {
    final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
    return '$h:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'ص' : 'م'}';
  }

  @override
  Widget build(BuildContext context) {
    if (failed) return msg('تعذّر تحديد الموقع. فعّل الموقع وامنح التطبيق الإذن.', load);
    if (times == null) return const Center(child: CircularProgressIndicator());
    final now = DateTime.now();
    int next = times!.indexWhere((e) => e.$2.isAfter(now));
    final nextTime = next == -1 ? tomorrowFajr! : times![next].$2;
    final nextName = next == -1 ? 'الفجر' : times![next].$1;
    final d = nextTime.difference(now);
    String two(int n) => n.toString().padLeft(2, '0');
    HijriCalendar.setLocal('ar');
    final h = HijriCalendar.now();
    return ListView(padding: const EdgeInsets.all(16), children: [
      Center(
          child: Text('${h.hDay} ${h.longMonthName} ${h.hYear} هـ',
              style: const TextStyle(fontSize: 18, color: Colors.white70))),
      const SizedBox(height: 12),
      gradCard(Column(children: [
        Text('الصلاة القادمة: $nextName', style: const TextStyle(fontSize: 18)),
        const SizedBox(height: 8),
        Text('${two(d.inHours)}:${two(d.inMinutes % 60)}:${two(d.inSeconds % 60)}',
            style: const TextStyle(fontSize: 40, fontWeight: FontWeight.bold)),
      ])),
      const SizedBox(height: 12),
      for (var i = 0; i < times!.length; i++)
        Container(
          margin: const EdgeInsets.symmetric(vertical: 4),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          decoration: BoxDecoration(
              color: cardC,
              borderRadius: BorderRadius.circular(16),
              border: i == next ? Border.all(color: rose, width: 1.5) : null),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(times![i].$1, style: const TextStyle(fontSize: 18)),
            Text(fmt(times![i].$2),
                style: const TextStyle(fontSize: 18, color: Colors.white70)),
          ]),
        ),
    ]);
  }
}

// ---------- القبلة ----------
class QiblaPage extends StatefulWidget {
  const QiblaPage({super.key});
  @override
  State<QiblaPage> createState() => _QiblaPageState();
}

class _QiblaPageState extends State<QiblaPage> {
  double? qibla;
  bool failed = false;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() => failed = false);
    final l = await getLoc();
    if (l == null) {
      setState(() => failed = true);
      return;
    }
    const kLat = 21.4225, kLng = 39.8262;
    double r(double x) => x * m.pi / 180;
    final dl = r(kLng - l.$2);
    final y = m.sin(dl) * m.cos(r(kLat));
    final x = m.cos(r(l.$1)) * m.sin(r(kLat)) -
        m.sin(r(l.$1)) * m.cos(r(kLat)) * m.cos(dl);
    setState(() => qibla = (m.atan2(y, x) * 180 / m.pi + 360) % 360);
  }

  @override
  Widget build(BuildContext context) {
    if (failed) return msg('تعذّر تحديد الموقع.', load);
    if (qibla == null) return const Center(child: CircularProgressIndicator());
    return StreamBuilder<CompassEvent>(
      stream: FlutterCompass.events,
      builder: (c, s) {
        final heading = s.data?.heading;
        if (heading == null) {
          return const Center(child: Text('البوصلة غير متاحة على هذا الجهاز'));
        }
        final angle = (qibla! - heading) * m.pi / 180;
        final aligned = ((qibla! - heading + 540) % 360 - 180).abs() < 3;
        return Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(aligned ? 'أنت في اتجاه القبلة ✓' : 'دوّر الموبايل ناحية السهم',
              style: TextStyle(
                  fontSize: 18, color: aligned ? Colors.pinkAccent : Colors.white70)),
          const SizedBox(height: 30),
          Container(
            width: 260,
            height: 260,
            decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: cardC,
                border: Border.all(color: aligned ? rose : plum, width: 3)),
            child: Transform.rotate(
                angle: angle,
                child: ShaderMask(
                    shaderCallback: (r) => grad.createShader(r),
                    child: const Icon(Icons.navigation,
                        size: 170, color: Colors.white))),
          ),
          const SizedBox(height: 24),
          Text('زاوية القبلة: ${qibla!.toStringAsFixed(1)}°',
              style: const TextStyle(color: Colors.white70)),
        ]);
      },
    );
  }
}

// ---------- القرآن ----------
class QuranPage extends StatefulWidget {
  const QuranPage({super.key});
  @override
  State<QuranPage> createState() => _QuranPageState();
}

class _QuranPageState extends State<QuranPage> {
  List? surahs;
  bool failed = false;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() => failed = false);
    final p = await SharedPreferences.getInstance();
    try {
      var raw = p.getString('surahs');
      if (raw == null) {
        final r = await http
            .get(Uri.parse('https://api.alquran.cloud/v1/surah'))
            .timeout(const Duration(seconds: 20));
        raw = r.body;
        jsonDecode(raw)['data'];
        await p.setString('surahs', raw);
      }
      setState(() => surahs = jsonDecode(raw!)['data']);
    } catch (_) {
      setState(() => failed = true);
    }
  }

  void open(String name, int n) {
    setLast(name, n);
    Navigator.push(context, MaterialPageRoute(builder: (_) => SurahPage(n, name)));
  }

  @override
  Widget build(BuildContext context) {
    if (failed) return msg('محتاج إنترنت أول مرة لتحميل القرآن، وبعدها يشتغل بدون نت.', load);
    if (surahs == null) return const Center(child: CircularProgressIndicator());
    return ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        itemCount: surahs!.length + 1,
        itemBuilder: (c, idx) {
          if (idx == 0) {
            return ValueListenableBuilder<String?>(
                valueListenable: lastRead,
                builder: (c, v, _) {
                  final parts = (v ?? '').split('|');
                  return GestureDetector(
                    onTap: v == null ? null : () => open(parts[0], int.parse(parts[1])),
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(20),
                      height: 120,
                      decoration: BoxDecoration(
                          gradient: grad, borderRadius: BorderRadius.circular(24)),
                      child: Row(children: [
                        const Icon(Icons.auto_stories, size: 56, color: Colors.white54),
                        const Spacer(),
                        Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              const Text('آخر قراءة', style: TextStyle(color: Colors.white70)),
                              Text(v == null ? 'لسه ما بدأتش' : 'سورة ${parts[0]}',
                                  style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                            ]),
                      ]),
                    ),
                  );
                });
          }
          final s = surahs![idx - 1];
          return Column(children: [
            InkWell(
              onTap: () => open(s['name'], s['number']),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Row(children: [
                  Stack(alignment: Alignment.center, children: [
                    const Icon(Icons.hexagon_outlined, size: 54, color: Color(0xFFB04CE0)),
                    Text('${s['number']}', style: const TextStyle(fontSize: 16)),
                  ]),
                  const SizedBox(width: 14),
                  Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(s['name'], style: const TextStyle(fontSize: 22)),
                    Text(
                        '${s['revelationType'] == 'Meccan' ? 'مكية' : 'مدنية'} ● آياتها ${s['numberOfAyahs']} آية',
                        style: const TextStyle(color: Colors.white54)),
                  ])),
                  Text(s['englishName'],
                      style: const TextStyle(color: Color(0xFFB04CE0), fontSize: 15)),
                ]),
              ),
            ),
            const Divider(color: Colors.white12, height: 1),
          ]);
        });
  }
}

class SurahPage extends StatefulWidget {
  final int n;
  final String name;
  const SurahPage(this.n, this.name, {super.key});
  @override
  State<SurahPage> createState() => _SurahPageState();
}

class _SurahPageState extends State<SurahPage> {
  List? ayahs;
  bool failed = false;
  double size = 26;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() => failed = false);
    final p = await SharedPreferences.getInstance();
    final key = 'surah_${widget.n}';
    try {
      var raw = p.getString(key);
      if (raw == null) {
        final r = await http
            .get(Uri.parse('https://api.alquran.cloud/v1/surah/${widget.n}/quran-uthmani'))
            .timeout(const Duration(seconds: 20));
        raw = r.body;
        jsonDecode(raw)['data']['ayahs'];
        await p.setString(key, raw);
      }
      setState(() => ayahs = jsonDecode(raw!)['data']['ayahs']);
    } catch (_) {
      setState(() => failed = true);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.name), actions: [
          IconButton(
              icon: const Icon(Icons.text_decrease),
              onPressed: () => setState(() => size = (size - 2).clamp(18, 44))),
          IconButton(
              icon: const Icon(Icons.text_increase),
              onPressed: () => setState(() => size = (size + 2).clamp(18, 44))),
        ]),
        body: failed
            ? msg('تعذّر التحميل. تأكد من الإنترنت.', load)
            : ayahs == null
                ? const Center(child: CircularProgressIndicator())
                : SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: Text.rich(
                      TextSpan(children: [
                        for (final a in ayahs!) ...[
                          TextSpan(text: '${a['text']} '),
                          TextSpan(
                              text: '﴿${a['numberInSurah']}﴾ ',
                              style: const TextStyle(color: rose)),
                        ]
                      ]),
                      textAlign: TextAlign.justify,
                      style: TextStyle(fontSize: size, height: 2.1),
                    )),
      );
}

// ---------- الأذكار ----------
const cats = <(String, IconData, Color, List<(String, int)>)>[
  ('أذكار الصباح', Icons.wb_sunny, Color(0xFF6B5A2A), [
    ('أَصْبَحْنَا وَأَصْبَحَ الْمُلْكُ لِلَّهِ، وَالْحَمْدُ لِلَّهِ، لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ', 1),
    ('حَسْبِيَ اللَّهُ لَا إِلَهَ إِلَّا هُوَ عَلَيْهِ تَوَكَّلْتُ وَهُوَ رَبُّ الْعَرْشِ الْعَظِيمِ', 7),
    ('بِسْمِ اللَّهِ الَّذِي لَا يَضُرُّ مَعَ اسْمِهِ شَيْءٌ فِي الْأَرْضِ وَلَا فِي السَّمَاءِ وَهُوَ السَّمِيعُ الْعَلِيمُ', 3),
    ('سُبْحَانَ اللَّهِ وَبِحَمْدِهِ', 100),
    ('أَسْتَغْفِرُ اللَّهَ وَأَتُوبُ إِلَيْهِ', 100),
  ]),
  ('أذكار المساء', Icons.nightlight_round, Color(0xFF45337A), [
    ('أَمْسَيْنَا وَأَمْسَى الْمُلْكُ لِلَّهِ، وَالْحَمْدُ لِلَّهِ، لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ', 1),
    ('حَسْبِيَ اللَّهُ لَا إِلَهَ إِلَّا هُوَ عَلَيْهِ تَوَكَّلْتُ وَهُوَ رَبُّ الْعَرْشِ الْعَظِيمِ', 7),
    ('بِسْمِ اللَّهِ الَّذِي لَا يَضُرُّ مَعَ اسْمِهِ شَيْءٌ فِي الْأَرْضِ وَلَا فِي السَّمَاءِ وَهُوَ السَّمِيعُ الْعَلِيمُ', 3),
    ('سُبْحَانَ اللَّهِ وَبِحَمْدِهِ', 100),
  ]),
  ('أذكار الاستيقاظ', Icons.alarm, Color(0xFF42231F), [
    ('الْحَمْدُ لِلَّهِ الَّذِي أَحْيَانَا بَعْدَ مَا أَمَاتَنَا وَإِلَيْهِ النُّشُورُ', 1),
  ]),
  ('أذكار النوم', Icons.bedtime, Color(0xFF1F6068), [
    ('بِاسْمِكَ اللَّهُمَّ أَمُوتُ وَأَحْيَا', 1),
    ('سُبْحَانَ اللَّهِ', 33),
    ('الْحَمْدُ لِلَّهِ', 33),
    ('اللَّهُ أَكْبَرُ', 34),
  ]),
  ('أذكار بعد الصلاة', Icons.mosque, Color(0xFF1B3A63), [
    ('أَسْتَغْفِرُ اللَّهَ', 3),
    ('سُبْحَانَ اللَّهِ', 33),
    ('الْحَمْدُ لِلَّهِ', 33),
    ('اللَّهُ أَكْبَرُ', 33),
    ('لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ', 1),
  ]),
];

class AdhkarPage extends StatelessWidget {
  const AdhkarPage({super.key});
  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
        for (final c in cats)
          GestureDetector(
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AdhkarList(c))),
            child: Container(
              height: 120,
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(color: c.$3, borderRadius: BorderRadius.circular(24)),
              child: Row(children: [
                Text(c.$1, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                const Spacer(),
                Icon(c.$2, size: 64, color: Colors.white54),
              ]),
            ),
          ),
      ]);
}

class AdhkarList extends StatefulWidget {
  final (String, IconData, Color, List<(String, int)>) cat;
  const AdhkarList(this.cat, {super.key});
  @override
  State<AdhkarList> createState() => _AdhkarListState();
}

class _AdhkarListState extends State<AdhkarList> {
  late final List<int> left = widget.cat.$4.map((e) => e.$2).toList();
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.cat.$1)),
        body: ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: left.length,
            itemBuilder: (c, i) {
              final done = left[i] == 0;
              return GestureDetector(
                onTap: () {
                  if (left[i] > 0) {
                    HapticFeedback.lightImpact();
                    setState(() => left[i]--);
                  }
                },
                child: Container(
                  margin: const EdgeInsets.symmetric(vertical: 6),
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                      gradient: done ? null : grad,
                      color: done ? cardC : null,
                      borderRadius: BorderRadius.circular(20)),
                  child: Column(children: [
                    Text(widget.cat.$4[i].$1,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 20, height: 1.9)),
                    const SizedBox(height: 8),
                    Text(done ? '✓ تم' : 'المتبقي: ${left[i]}',
                        style: const TextStyle(color: Colors.white70)),
                  ]),
                ),
              );
            }),
      );
}

// ---------- المسبحة ----------
const tasbeehs = [
  'سُبْحَانَ اللَّهِ',
  'الْحَمْدُ لِلَّهِ',
  'اللَّهُ أَكْبَرُ',
  'لَا إِلَهَ إِلَّا اللَّهُ',
  'أَسْتَغْفِرُ اللَّهَ',
];

class TasbeehPage extends StatefulWidget {
  const TasbeehPage({super.key});
  @override
  State<TasbeehPage> createState() => _TasbeehPageState();
}

class _TasbeehPageState extends State<TasbeehPage> {
  int idx = 0, count = 0, today = 0, total = 0, target = 33, taps = 0;

  String get dayKey {
    final n = DateTime.now();
    return '${n.year}-${n.month}-${n.day}';
  }

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      setState(() {
        total = p.getInt('total') ?? 0;
        today = p.getString('day') == dayKey ? (p.getInt('today') ?? 0) : 0;
      });
    });
  }

  Future<void> tap() async {
    HapticFeedback.lightImpact();
    setState(() {
      taps++;
      count++;
      today++;
      total++;
      if (count >= target) {
        count = 0;
        HapticFeedback.heavyImpact();
      }
    });
    final p = await SharedPreferences.getInstance();
    p.setInt('total', total);
    p.setInt('today', today);
    p.setString('day', dayKey);
  }

  void move(int d) => setState(() {
        idx = (idx + d) % tasbeehs.length;
        count = 0;
      });

  @override
  Widget build(BuildContext context) => Column(children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          TextButton.icon(
              onPressed: () => move(1),
              icon: const Icon(Icons.arrow_back_ios, size: 16),
              label: const Text('التالي')),
          IconButton(
              onPressed: () => setState(() => count = 0),
              icon: const Icon(Icons.refresh, color: Colors.orange)),
          TextButton.icon(
              onPressed: () => move(tasbeehs.length - 1),
              icon: const Text('السابق'),
              label: const Icon(Icons.arrow_forward_ios, size: 16)),
        ]),
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(color: const Color(0xFF2A1238), borderRadius: BorderRadius.circular(22)),
          child: Column(children: [
            Text(tasbeehs[idx],
                style: const TextStyle(fontSize: 32, color: Colors.orange, fontWeight: FontWeight.bold)),
            const SizedBox(height: 14),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text('اليوم: $today', style: const TextStyle(color: Colors.white70)),
              Wrap(spacing: 6, children: [
                for (final t in [33, 100, 1000])
                  ChoiceChip(
                      label: Text('$t'),
                      selected: target == t,
                      selectedColor: plum,
                      onSelected: (_) => setState(() {
                            target = t;
                            count = 0;
                          })),
              ]),
              Text('الإجمالي: $total', style: const TextStyle(color: Colors.white70)),
            ]),
          ]),
        ),
        Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: tap,
            child: Stack(children: [
              TweenAnimationBuilder<double>(
                  tween: Tween<double>(end: taps * 0.5),
                  duration: const Duration(milliseconds: 180),
                  builder: (c, v, _) => CustomPaint(painter: BeadsPainter(v), size: Size.infinite)),
              Align(
                  alignment: const Alignment(0, -0.75),
                  child: Text('$count',
                      style: const TextStyle(fontSize: 90, fontWeight: FontWeight.bold))),
            ]),
          ),
        ),
      ]);
}

class BeadsPainter extends CustomPainter {
  final double phase;
  BeadsPainter(this.phase);
  @override
  void paint(Canvas c, Size s) {
    final p0 = Offset(0, s.height * 0.25);
    final p1 = Offset(s.width * 0.6, s.height * 0.4);
    final p2 = Offset(s.width * 0.95, s.height);
    final path = Path()
      ..moveTo(p0.dx, p0.dy)
      ..quadraticBezierTo(p1.dx, p1.dy, p2.dx, p2.dy);
    c.drawPath(
        path,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4);
    const n = 8;
    for (var k = 0; k < n; k++) {
      var u = ((k - phase) % n) / n;
      if (u < 0) u += 1;
      final x = (1 - u) * (1 - u) * p0.dx + 2 * (1 - u) * u * p1.dx + u * u * p2.dx;
      final y = (1 - u) * (1 - u) * p0.dy + 2 * (1 - u) * u * p1.dy + u * u * p2.dy;
      final a = m.sin(m.pi * u);
      c.drawCircle(Offset(x, y), 22 + 16 * u,
          Paint()..color = (k.isEven ? const Color(0xFFB04CE0) : plum).withOpacity(a));
    }
  }

  @override
  bool shouldRepaint(BeadsPainter o) => true;
}
