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

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  int i = 0;
  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
            child: IndexedStack(index: i, children: const [
          PrayerPage(),
          QiblaPage(),
          QuranPage(),
          AdhkarPage(),
          TasbeehPage(),
        ])),
        bottomNavigationBar: NavigationBar(
          selectedIndex: i,
          onDestinationSelected: (v) => setState(() => i = v),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.access_time), label: 'المواقيت'),
            NavigationDestination(icon: Icon(Icons.explore), label: 'القبلة'),
            NavigationDestination(icon: Icon(Icons.menu_book), label: 'القرآن'),
            NavigationDestination(icon: Icon(Icons.wb_twilight), label: 'الأذكار'),
            NavigationDestination(icon: Icon(Icons.touch_app), label: 'المسبحة'),
          ],
        ),
      );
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

  @override
  Widget build(BuildContext context) {
    if (failed) return msg('محتاج إنترنت أول مرة لتحميل القرآن، وبعدها يشتغل بدون نت.', load);
    if (surahs == null) return const Center(child: CircularProgressIndicator());
    return ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: surahs!.length,
        itemBuilder: (c, i) {
          final s = surahs![i];
          return Card(
            color: cardC,
            child: ListTile(
              leading: CircleAvatar(
                  backgroundColor: plum, child: Text('${s['number']}')),
              title: Text(s['name'], style: const TextStyle(fontSize: 20)),
              subtitle: Text('${s['numberOfAyahs']} آية'),
              onTap: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => SurahPage(s['number'], s['name']))),
            ),
          );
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
            .get(Uri.parse(
                'https://api.alquran.cloud/v1/surah/${widget.n}/quran-uthmani'))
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
const adhkar = [
  ('أَصْبَحْنَا وَأَصْبَحَ الْمُلْكُ لِلَّهِ، وَالْحَمْدُ لِلَّهِ، لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ', 1),
  ('حَسْبِيَ اللَّهُ لَا إِلَهَ إِلَّا هُوَ عَلَيْهِ تَوَكَّلْتُ وَهُوَ رَبُّ الْعَرْشِ الْعَظِيمِ', 7),
  ('بِسْمِ اللَّهِ الَّذِي لَا يَضُرُّ مَعَ اسْمِهِ شَيْءٌ فِي الْأَرْضِ وَلَا فِي السَّمَاءِ وَهُوَ السَّمِيعُ الْعَلِيمُ', 3),
  ('سُبْحَانَ اللَّهِ وَبِحَمْدِهِ', 100),
  ('أَسْتَغْفِرُ اللَّهَ وَأَتُوبُ إِلَيْهِ', 100),
  ('لَا حَوْلَ وَلَا قُوَّةَ إِلَّا بِاللَّهِ', 10),
  ('اللَّهُمَّ صَلِّ وَسَلِّمْ عَلَى نَبِيِّنَا مُحَمَّدٍ', 10),
];

class AdhkarPage extends StatefulWidget {
  const AdhkarPage({super.key});
  @override
  State<AdhkarPage> createState() => _AdhkarPageState();
}

class _AdhkarPageState extends State<AdhkarPage> {
  late List<int> left = adhkar.map((e) => e.$2).toList();
  @override
  Widget build(BuildContext context) => ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: adhkar.length,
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
              Text(adhkar[i].$1,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 20, height: 1.9)),
              const SizedBox(height: 8),
              Text(done ? '✓ تم' : 'المتبقي: ${left[i]}',
                  style: const TextStyle(color: Colors.white70)),
            ]),
          ),
        );
      });
}

// ---------- المسبحة ----------
class TasbeehPage extends StatefulWidget {
  const TasbeehPage({super.key});
  @override
  State<TasbeehPage> createState() => _TasbeehPageState();
}

class _TasbeehPageState extends State<TasbeehPage> {
  int count = 0, total = 0, target = 33;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      setState(() => total = p.getInt('total') ?? 0);
    });
  }

  Future<void> tap() async {
    HapticFeedback.lightImpact();
    setState(() {
      count++;
      total++;
      if (count >= target) {
        count = 0;
        HapticFeedback.heavyImpact();
      }
    });
    (await SharedPreferences.getInstance()).setInt('total', total);
  }

  @override
  Widget build(BuildContext context) =>
      Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Wrap(spacing: 8, children: [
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
        const SizedBox(height: 30),
        GestureDetector(
          onTap: tap,
          child: Container(
            width: 240,
            height: 240,
            decoration: const BoxDecoration(shape: BoxShape.circle, gradient: grad),
            alignment: Alignment.center,
            child: Text('$count',
                style: const TextStyle(fontSize: 80, fontWeight: FontWeight.bold)),
          ),
        ),
        const SizedBox(height: 24),
        Text('الإجمالي: $total', style: const TextStyle(color: Colors.white70)),
        TextButton(
            onPressed: () => setState(() => count = 0),
            child: const Text('تصفير العدّاد')),
      ]);
}
