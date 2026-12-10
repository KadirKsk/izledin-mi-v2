
import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'api_anahtari.dart';

part 'yeni_ozellikler.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const IzledinMiApp());
}

// --------------------------------------------------
// TASARIM
// --------------------------------------------------

const Color arkaPlan = Color(0xFF070708);
const Color kartRengi = Color(0xFF141417);
const Color kartAcik = Color(0xFF1F1F24);
const Color netflixKirmizi = Color(0xFFE50914);
const Color koyuKirmizi = Color(0xFF6B080E);
const Color altinVurgu = Color(0xFFF5A623);
const Color solukYazi = Color(0xFFA8A8B3);
const String posterAdresi = 'https://image.tmdb.org/t/p/w500';

const List<String> filmKategorileri = [
  'İzlediklerim',
  'İzleyeceklerim',
];

const List<String> diziKategorileri = [
  'İzlediklerim',
  'İzleyeceklerim',
  'İzlemeye Devam Ettiklerim',
];

String eskiKayitAnahtari(String tur, String kategori) =>
    'arsiv_${tur}_$kategori';

String icerikAdi(Map<String, dynamic> icerik) =>
    (icerik['ozelIsim'] ?? 'İsimsiz içerik').toString();

Route<T> sinematikGecis<T>(Widget sayfa) {
  return PageRouteBuilder<T>(
    transitionDuration: const Duration(milliseconds: 340),
    reverseTransitionDuration: const Duration(milliseconds: 260),
    pageBuilder: (_, animation, secondaryAnimation) => sayfa,
    transitionsBuilder: (_, animation, secondaryAnimation, child) {
      final egrili = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: egrili,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0.03, 0.02),
            end: Offset.zero,
          ).animate(egrili),
          child: child,
        ),
      );
    },
  );
}

List<BoxShadow> kirmiziGolge({
  double opacity = 0.35,
  double blur = 14,
}) {
  return [
    BoxShadow(
      color: netflixKirmizi.withOpacity(opacity),
      blurRadius: blur,
      spreadRadius: -2,
      offset: const Offset(0, 8),
    ),
    BoxShadow(
      color: Colors.black.withOpacity(0.75),
      blurRadius: blur * 1.1,
      offset: const Offset(0, 10),
    ),
  ];
}

List<BoxShadow> kartGolgesi({bool vurgulu = false}) {
  return [
    BoxShadow(
      color: Colors.black.withOpacity(0.72),
      blurRadius: 12,
      offset: const Offset(0, 8),
    ),
    if (vurgulu)
      BoxShadow(
        color: netflixKirmizi.withOpacity(0.18),
        blurRadius: 16,
        offset: const Offset(0, 4),
      ),
  ];
}

// --------------------------------------------------
// ARŞİV KAYIT SİSTEMİ
// --------------------------------------------------

class ArsivDeposu {
  static const String anahtar = 'izledinmi_merkezi_arsiv_v2';
  static final Future<SharedPreferences> _prefsFuture =
      SharedPreferences.getInstance();
  static Map<String, dynamic>? _arsivCache;

  static void onbellekSifirla() => _arsivCache = null;

  static Future<Map<String, dynamic>> tumunuOku() async {
    final mevcut = _arsivCache;
    if (mevcut != null) return mevcut;

    final prefs = await _prefsFuture;
    final veri = prefs.getString(anahtar);
    if (veri == null || veri.isEmpty) {
      _arsivCache = <String, dynamic>{};
      return _arsivCache!;
    }

    try {
      final cozulmus = jsonDecode(veri);
      _arsivCache = cozulmus is Map
          ? Map<String, dynamic>.from(cozulmus)
          : <String, dynamic>{};
    } catch (_) {
      _arsivCache = <String, dynamic>{};
    }
    return _arsivCache!;
  }

  static Future<List<Map<String, dynamic>>> kategoriOku(
    String tur,
    String kategori,
  ) async {
    final prefs = await _prefsFuture;
    final arsiv = await tumunuOku();
    final turVerisi = arsiv[tur];

    if (turVerisi is Map && turVerisi[kategori] is List) {
      return (turVerisi[kategori] as List)
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }

    final eskiVeri = prefs.getString(eskiKayitAnahtari(tur, kategori));

    if (eskiVeri != null && eskiVeri.isNotEmpty) {
      try {
        final cozulmus = jsonDecode(eskiVeri);
        if (cozulmus is List) {
          final eskiListe = cozulmus
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
          await kategoriKaydet(tur, kategori, eskiListe);
          return eskiListe;
        }
      } catch (_) {
        return [];
      }
    }
    return [];
  }

  static Future<void> kategoriKaydet(
    String tur,
    String kategori,
    List<Map<String, dynamic>> liste,
  ) async {
    final prefs = await _prefsFuture;
    final arsiv = await tumunuOku();

    if (arsiv[tur] is! Map) {
      arsiv[tur] = <String, dynamic>{};
    }

    final turVerisi = Map<String, dynamic>.from(arsiv[tur]);
    turVerisi[kategori] = liste;
    arsiv[tur] = turVerisi;

    final basarili = await prefs.setString(anahtar, jsonEncode(arsiv));
    if (!basarili) throw Exception('Arşiv kaydedilemedi.');
    _arsivCache = arsiv;
  }

  static Future<void> icerikSil(
    String tur,
    String kategori,
    dynamic id,
  ) async {
    final liste = await kategoriOku(tur, kategori);
    liste.removeWhere((e) => e['id'] == id);
    await kategoriKaydet(tur, kategori, liste);
  }

  static Future<void> icerikTasima(
    String tur,
    String eskiKategori,
    String yeniKategori,
    Map<String, dynamic> yeniIcerik,
  ) async {
    if (eskiKategori == yeniKategori) {
      final liste = await kategoriOku(tur, eskiKategori);
      final index = liste.indexWhere((e) => e['id'] == yeniIcerik['id']);
      if (index >= 0) {
        liste[index] = yeniIcerik;
      } else {
        liste.add(yeniIcerik);
      }
      await kategoriKaydet(tur, eskiKategori, liste);
      return;
    }

    final eskiListe = await kategoriOku(tur, eskiKategori);
    eskiListe.removeWhere((e) => e['id'] == yeniIcerik['id']);

    final yeniListe = await kategoriOku(tur, yeniKategori);
    yeniListe.removeWhere((e) => e['id'] == yeniIcerik['id']);
    yeniListe.add(yeniIcerik);

    await kategoriKaydet(tur, yeniKategori, yeniListe);
    await kategoriKaydet(tur, eskiKategori, eskiListe);
  }

  static Future<void> icerikEkle(
    String tur,
    String kategori,
    Map<String, dynamic> icerik,
  ) async {
    final liste = await kategoriOku(tur, kategori);
    if (liste.any((e) => e['id'] == icerik['id'])) {
      throw Exception('Bu içerik zaten kayıtlı.');
    }
    liste.add(icerik);
    await kategoriKaydet(tur, kategori, liste);
  }
}

// --------------------------------------------------
// TMDB YARDIMCILARI
// --------------------------------------------------

Future<Map<String, dynamic>> tmdbGet(String yol) async {
  final adres = Uri.https(
    'api.themoviedb.org',
    yol,
    {
      'api_key': ApiAnahtari.tmdb,
      'language': 'tr-TR',
    },
  );

  final cevap = await http.get(adres).timeout(
    const Duration(seconds: 15),
  );

  if (cevap.statusCode != 200) {
    throw Exception('TMDB bağlantı hatası: ${cevap.statusCode}');
  }

  final veri = jsonDecode(cevap.body);
  if (veri is! Map) throw Exception('Geçersiz TMDB yanıtı.');
  return Map<String, dynamic>.from(veri);
}

// --------------------------------------------------
// UYGULAMA
// --------------------------------------------------

class IzledinMiApp extends StatelessWidget {
  const IzledinMiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'İzledin mi?',
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: arkaPlan,
        colorScheme: ColorScheme.fromSeed(
          seedColor: netflixKirmizi,
          primary: netflixKirmizi,
          secondary: altinVurgu,
          surface: kartRengi,
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
        fontFamily: 'Roboto',
        appBarTheme: const AppBarTheme(
          backgroundColor: arkaPlan,
          foregroundColor: Colors.white,
          elevation: 0,
          centerTitle: false,
          titleTextStyle: TextStyle(
            color: Colors.white,
            fontSize: 21,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
          ),
          iconTheme: IconThemeData(color: altinVurgu),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: netflixKirmizi,
            foregroundColor: Colors.white,
            elevation: 5,
            shadowColor: netflixKirmizi.withOpacity(0.28),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            textStyle: const TextStyle(
              fontWeight: FontWeight.w800,
              letterSpacing: 0.2,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(13),
            ),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: kartRengi,
          hintStyle: const TextStyle(color: solukYazi),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 16,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: Colors.white.withOpacity(0.08)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: altinVurgu, width: 1.4),
          ),
        ),
        floatingActionButtonTheme: FloatingActionButtonThemeData(
          backgroundColor: netflixKirmizi,
          foregroundColor: Colors.white,
          elevation: 7,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        snackBarTheme: SnackBarThemeData(
          backgroundColor: kartAcik,
          contentTextStyle: const TextStyle(color: Colors.white),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: altinVurgu.withOpacity(0.35)),
          ),
        ),
      ),
      home: const AnaSayfa(),
    );
  }
}


// --------------------------------------------------
// ORTAK POSTER
// --------------------------------------------------

class PosterGorseli extends StatelessWidget {
  final String? poster;
  final double? width;
  final double? height;

  const PosterGorseli({
    super.key,
    required this.poster,
    this.width,
    this.height,
  });

  Widget bosPoster() {
    return Container(
      width: width,
      height: height,
      color: kartAcik,
      alignment: Alignment.center,
      child: const Icon(
        Icons.movie_outlined,
        color: altinVurgu,
        size: 38,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final yol = poster?.trim() ?? '';
    if (yol.isEmpty) return bosPoster();

    final adres = yol.startsWith('http')
        ? yol
        : '$posterAdresi$yol';

    final dpr = MediaQuery.devicePixelRatioOf(context);
    final cacheWidth = width == null
        ? 600
        : (width! * dpr).round().clamp(1, 1200);
    final cacheHeight = height == null
        ? 900
        : (height! * dpr).round().clamp(1, 1800);

    return Image.network(
      adres,
      width: width,
      height: height,
      fit: BoxFit.cover,
      cacheWidth: cacheWidth,
      cacheHeight: cacheHeight,
      filterQuality: FilterQuality.low,
      gaplessPlayback: true,
      errorBuilder: (context, error, stackTrace) => bosPoster(),
      loadingBuilder: (context, child, progress) {
        if (progress == null) return child;
        return Container(
          width: width,
          height: height,
          color: kartAcik,
          alignment: Alignment.center,
          child: const SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: netflixKirmizi,
            ),
          ),
        );
      },
    );
  }
}

// --------------------------------------------------
// ANA SAYFA
// --------------------------------------------------

class AnaSayfa extends StatefulWidget {
  const AnaSayfa({super.key});

  @override
  State<AnaSayfa> createState() => _AnaSayfaState();
}

class _AnaSayfaState extends State<AnaSayfa> {

  void sayfayaGit(Widget sayfa) {
    Navigator.push(context, sinematikGecis(sayfa));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF33080C), Color(0xFF120608), arkaPlan],
            stops: [0, 0.35, 1],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 25, 24, 12),
                child: Row(
                  children: [
                    Text(
                      'İZLEDİN Mİ?',
                      style: TextStyle(
                        color: netflixKirmizi,
                        fontSize: 29,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -1.1,
                        shadows: [
                          Shadow(
                            color: netflixKirmizi.withOpacity(0.55),
                            blurRadius: 12,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(Icons.circle, color: altinVurgu, size: 7),
                    const Spacer(),
                    const Icon(
                      Icons.person_outline,
                      color: altinVurgu,
                      size: 26,
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(22, 14, 22, 26),
                  children: [
                    Container(
                      height: 326,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(26),
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFF6B0C13), Color(0xFF26080B), Color(0xFF101014)],
                        ),
                        border: Border.all(color: altinVurgu.withOpacity(0.24)),
                        boxShadow: kirmiziGolge(opacity: 0.32, blur: 24),
                      ),
                      child: Stack(
                        children: [
                          Positioned(
                            top: 18,
                            right: 18,
                            child: Icon(
                              Icons.local_movies_rounded,
                              size: 118,
                              color: Colors.white.withOpacity(0.055),
                            ),
                          ),
                          Positioned(
                            top: 28,
                            right: 31,
                            child: Icon(
                              Icons.auto_awesome,
                              size: 25,
                              color: altinVurgu.withOpacity(0.55),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.all(25),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                            const Text(
                              'SENİN FİLM VE DİZİ DÜNYAN',
                              style: TextStyle(
                                color: altinVurgu,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 1.5,
                              ),
                            ),
                            const SizedBox(height: 15),
                            const Text(
                              'Ne izledin?\nNerede kaldın?',
                              style: TextStyle(
                                fontSize: 33,
                                height: 1.12,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const SizedBox(height: 11),
                            const Text(
                              'Filmlerini ve dizilerini tek bir yerde topla.',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 20),
                            SizedBox(
                              height: 46,
                              width: double.infinity,
                              child: ElevatedButton.icon(
                                onPressed: () => sayfayaGit(
                                  const ArsivHikayeSayfasi(),
                                ),
                                icon: const Icon(
                                  Icons.auto_awesome,
                                  color: netflixKirmizi,
                                ),
                                label: const Text(
                                  'Arşivimi keşfet',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  foregroundColor: Colors.black,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(13),
                                  ),
                                ),
                              ),
                            ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 30),
                    const Text(
                      'Koleksiyonun',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'İzleme dünyanı yönet.',
                      style: TextStyle(color: solukYazi, fontSize: 12),
                    ),
                    const SizedBox(height: 17),
                    _AnaKategoriKarti(
                      baslik: 'Filmler',
                      aciklama: 'Film koleksiyonun',
                      ikon: Icons.movie_creation_outlined,
                      renk: const Color(0xFF8C111A),
                      vurguRengi: altinVurgu,
                      onTap: () => sayfayaGit(const FilmlerSayfasi()),
                    ),
                    const SizedBox(height: 14),
                    _AnaKategoriKarti(
                      baslik: 'Diziler',
                      aciklama: 'Dizilerin ve bölüm ilerlemen',
                      ikon: Icons.live_tv_rounded,
                      renk: const Color(0xFF4A0C12),
                      vurguRengi: netflixKirmizi,
                      onTap: () => sayfayaGit(const DizilerSayfasi()),
                    ),
                    const SizedBox(height: 14),
_AnaKategoriKarti(
  baslik: 'İstatistikler',
  aciklama: 'Ne kadar izlediğini gör',
  ikon: Icons.insights_rounded,
  renk: const Color(0xFF5A3A08),
  vurguRengi: altinVurgu,
  onTap: () => sayfayaGit(const IstatistikSayfasi()),
),
                    const SizedBox(height: 14),
                    _AnaKategoriKarti(
                      baslik: 'Favoriler, listeler ve takvim',
                      aciklama: 'Favorilerini, özel listelerini ve izleme günlüğünü yönet',
                      ikon: Icons.collections_bookmark_rounded,
                      renk: const Color(0xFF3B1720),
                      vurguRengi: altinVurgu,
                      onTap: () => sayfayaGit(const EkOzelliklerSayfasi()),
                    ),
                    const SizedBox(height: 30),
                    const Center(
                      child: Text(
                        'FİLM VE DİZİ KOLEKSİYONUN-KADİR KESKİN',
                        style: TextStyle(
                          color: Colors.white30,
                          fontSize: 8,
                          letterSpacing: 1.6,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AnaKategoriKarti extends StatefulWidget {
  final String baslik;
  final String aciklama;
  final IconData ikon;
  final Color renk;
  final Color vurguRengi;
  final VoidCallback onTap;

  const _AnaKategoriKarti({
    required this.baslik,
    required this.aciklama,
    required this.ikon,
    required this.renk,
    required this.vurguRengi,
    required this.onTap,
  });

  @override
  State<_AnaKategoriKarti> createState() => _AnaKategoriKartiState();
}

class _AnaKategoriKartiState extends State<_AnaKategoriKarti> {
  bool basili = false;

  @override
  Widget build(BuildContext context) {
    return AnimatedScale(
      scale: basili ? 0.982 : 1,
      duration: const Duration(milliseconds: 140),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(19),
          gradient: const LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [Color(0xFF1B1114), Color(0xFF121216)],
          ),
          border: Border.all(
            color: basili
                ? widget.vurguRengi.withOpacity(0.55)
                : Colors.white.withOpacity(0.08),
          ),
          boxShadow: kartGolgesi(vurgulu: basili),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: widget.onTap,
            onHighlightChanged: (v) => setState(() => basili = v),
            borderRadius: BorderRadius.circular(19),
            child: Padding(
              padding: const EdgeInsets.all(17),
              child: Row(
                children: [
                  Container(
                    width: 58,
                    height: 58,
                    decoration: BoxDecoration(
                      color: widget.renk,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(widget.ikon, color: Colors.white, size: 27),
                  ),
                  const SizedBox(width: 15),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.baslik,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 17,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          widget.aciklama,
                          style: const TextStyle(
                            color: solukYazi,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.arrow_forward_ios_rounded,
                    color: widget.vurguRengi,
                    size: 16,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// --------------------------------------------------
// FİLM VE DİZİ KATEGORİLERİ
// --------------------------------------------------

class FilmlerSayfasi extends StatelessWidget {
  const FilmlerSayfasi({super.key});

  @override
  Widget build(BuildContext context) {
    return const KategoriSayfasi(
      baslik: 'Filmler',
      tur: 'movie',
      kategoriler: filmKategorileri,
    );
  }
}

class DizilerSayfasi extends StatelessWidget {
  const DizilerSayfasi({super.key});

  @override
  Widget build(BuildContext context) {
    return const KategoriSayfasi(
      baslik: 'Diziler',
      tur: 'tv',
      kategoriler: diziKategorileri,
    );
  }
}

class KategoriSayfasi extends StatelessWidget {
  final String baslik;
  final String tur;
  final List<String> kategoriler;

  const KategoriSayfasi({
    super.key,
    required this.baslik,
    required this.tur,
    required this.kategoriler,
  });

  @override
  Widget build(BuildContext context) {
    final ikonlar = [
      Icons.check_circle_outline,
      Icons.bookmark_outline,
      Icons.play_circle_outline,
    ];
    final aciklamalar = [
      'Tamamladığın yapımlar',
      'Daha sonra izleyeceklerin',
      'Kaldığın yerden devam et',
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(
          baslik,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'Koleksiyonun',
            style: TextStyle(fontSize: 25, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          const Text(
            'Arşivini kategorilere göre düzenle.',
            style: TextStyle(color: solukYazi, fontSize: 12),
          ),
          const SizedBox(height: 25),
          ...List.generate(kategoriler.length, (index) {
            final vurgu = index == 1 ? netflixKirmizi : altinVurgu;
            return Container(
              margin: const EdgeInsets.only(bottom: 14),
              decoration: BoxDecoration(
                color: kartRengi,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: vurgu.withOpacity(0.2)),
                boxShadow: kartGolgesi(),
              ),
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 11,
                ),
                leading: Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: vurgu.withOpacity(0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(ikonlar[index], color: vurgu),
                ),
                title: Text(
                  kategoriler[index],
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 5),
                  child: Text(
                    aciklamalar[index],
                    style: const TextStyle(color: solukYazi, fontSize: 11),
                  ),
                ),
                trailing: Icon(Icons.chevron_right, color: vurgu),
                onTap: () {
                  Navigator.push(
                    context,
                    sinematikGecis(
                      IcerikSayfasi(
                        baslik: kategoriler[index],
                        tur: tur,
                      ),
                    ),
                  );
                },
              ),
            );
          }),
        ],
      ),
    );
  }
}

// --------------------------------------------------
// ARŞİVİMİ KEŞFET - DOĞRUDAN KARIŞIK HİKÂYE
// --------------------------------------------------

class ArsivHikayeSayfasi extends StatefulWidget {
  const ArsivHikayeSayfasi({super.key});

  @override
  State<ArsivHikayeSayfasi> createState() => _ArsivHikayeSayfasiState();
}

class _ArsivHikayeSayfasiState extends State<ArsivHikayeSayfasi> {
  List<Map<String, dynamic>> icerikler = [];
  bool yukleniyor = true;
  int aktifIndex = 0;

  @override
  void initState() {
    super.initState();
    yukle();
  }

  Future<void> yukle() async {
    try {
      final liste = <Map<String, dynamic>>[];
      final gorulenler = <String>{};

      for (final kategori in filmKategorileri) {
        final kayitlar = await ArsivDeposu.kategoriOku('movie', kategori);

        for (final kayit in kayitlar) {
          final id = kayit['id']?.toString() ??
              kayit['ozelIsim']?.toString() ??
              Random().nextInt(999999).toString();

          final benzersizAnahtar = 'movie_$id';

          if (gorulenler.add(benzersizAnahtar)) {
            liste.add({
              ...kayit,
              '_tur': 'movie',
              'kategori': kategori,
            });
          }
        }
      }

      for (final kategori in diziKategorileri) {
        final kayitlar = await ArsivDeposu.kategoriOku('tv', kategori);

        for (final kayit in kayitlar) {
          final id = kayit['id']?.toString() ??
              kayit['ozelIsim']?.toString() ??
              Random().nextInt(999999).toString();

          final benzersizAnahtar = 'tv_$id';

          if (gorulenler.add(benzersizAnahtar)) {
            liste.add({
              ...kayit,
              '_tur': 'tv',
              'kategori': kategori,
            });
          }
        }
      }

      liste.shuffle(Random());

      if (!mounted) return;

      setState(() {
        icerikler = liste;
        yukleniyor = false;
        aktifIndex = 0;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => yukleniyor = false);
    }
  }

  void sonraki() {
    if (icerikler.isEmpty) return;

    setState(() {
      if (aktifIndex < icerikler.length - 1) {
        aktifIndex++;
      } else {
        aktifIndex = 0;
      }
    });
  }

  void onceki() {
    if (icerikler.isEmpty) return;

    setState(() {
      if (aktifIndex > 0) {
        aktifIndex--;
      } else {
        aktifIndex = icerikler.length - 1;
      }
    });
  }

  void karistir() {
    if (icerikler.length < 2) return;

    setState(() {
      icerikler.shuffle(Random());
      aktifIndex = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final aktifIcerik = icerikler.isEmpty ? null : icerikler[aktifIndex];

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        title: const Text('Arşivimden keşfet'),
        actions: [
          IconButton(
            tooltip: 'Karıştır',
            onPressed: karistir,
            icon: const Icon(Icons.shuffle, color: altinVurgu),
          ),
        ],
      ),
      body: yukleniyor
          ? const Center(
              child: CircularProgressIndicator(color: netflixKirmizi),
            )
          : icerikler.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.movie_filter_outlined,
                          size: 65,
                          color: altinVurgu,
                        ),
                        const SizedBox(height: 18),
                        const Text(
                          'Henüz keşfedilecek içerik yok.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'Önce Koleksiyonum bölümünden arşivine film veya dizi ekle.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: solukYazi),
                        ),
                      ],
                    ),
                  ),
                )
              : GestureDetector(
                  onHorizontalDragEnd: (details) {
                    final hiz = details.primaryVelocity ?? 0;

                    if (hiz < 0) {
                      sonraki();
                    } else if (hiz > 0) {
                      onceki();
                    }
                  },
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Positioned.fill(
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 300),
                          child: SizedBox.expand(
                            key: ValueKey(
                              '${aktifIcerik!['_tur']}_${aktifIcerik['id']}_$aktifIndex',
                            ),
                            child: PosterGorseli(
                              poster: aktifIcerik['poster']?.toString(),
                            ),
                          ),
                        ),
                      ),
                      Positioned.fill(
                        child: Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.black.withOpacity(0.72),
                                Colors.transparent,
                                Colors.black.withOpacity(0.96),
                              ],
                              stops: const [0, 0.38, 1],
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        top: 14,
                        left: 12,
                        right: 12,
                        child: Row(
                          children: List.generate(icerikler.length, (i) {
                            return Expanded(
                              child: Container(
                                height: 3,
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: i <= aktifIndex
                                      ? Colors.white
                                      : Colors.white.withOpacity(0.28),
                                  borderRadius: BorderRadius.circular(5),
                                ),
                              ),
                            );
                          }),
                        ),
                      ),
                      Positioned(
                        top: 34,
                        left: 18,
                        right: 18,
                        child: Row(
                          children: [
                            const Icon(
                              Icons.auto_awesome,
                              color: altinVurgu,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '${aktifIndex + 1} / ${icerikler.length}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const Spacer(),
                            IconButton(
                              onPressed: () => Navigator.pop(context),
                              icon: const Icon(
                                Icons.close,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Positioned(
                        top: 90,
                        bottom: 170,
                        left: 0,
                        right: 0,
                        child: Row(
                          children: [
                            Expanded(
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: onceki,
                                child: const SizedBox.expand(),
                              ),
                            ),
                            Expanded(
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: sonraki,
                                child: const SizedBox.expand(),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Positioned(
                        left: 25,
                        right: 25,
                        bottom: 35,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: netflixKirmizi,
                                borderRadius: BorderRadius.circular(7),
                              ),
                              child: Text(
                                aktifIcerik['_tur'] == 'movie'
                                    ? 'FİLM'
                                    : 'DİZİ',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 1.2,
                                  fontSize: 10,
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              icerikAdi(aktifIcerik),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 30,
                                fontWeight: FontWeight.w900,
                                shadows: [
                                  Shadow(
                                    color: Colors.black,
                                    blurRadius: 15,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 9),
                            Text(
                              aktifIcerik['kategori']?.toString() ?? '',
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 13,
                              ),
                            ),
                            if (aktifIcerik['_tur'] == 'tv' &&
                                aktifIcerik['kategori'] ==
                                    'İzlemeye Devam Ettiklerim')
                              Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Text(
                                  'Sezon ${aktifIcerik['sezon']} • Bölüm ${aktifIcerik['bolum']}',
                                  style: const TextStyle(
                                    color: altinVurgu,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            const SizedBox(height: 17),
                            Row(
                              children: [
                                OutlinedButton.icon(
                                  onPressed: onceki,
                                  icon: const Icon(Icons.arrow_back),
                                  label: const Text('Önceki'),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: Colors.white,
                                    side: const BorderSide(
                                      color: Colors.white54,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                ElevatedButton.icon(
                                  onPressed: sonraki,
                                  icon: const Icon(Icons.arrow_forward),
                                  label: const Text('Sonraki'),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: netflixKirmizi,
                                    foregroundColor: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
    );
  }
}


// --------------------------------------------------
// İÇERİK LİSTESİ
// --------------------------------------------------

class IcerikSayfasi extends StatefulWidget {
  final String baslik;
  final String tur;

  const IcerikSayfasi({
    super.key,
    required this.baslik,
    required this.tur,
  });

  @override
  State<IcerikSayfasi> createState() => _IcerikSayfasiState();
}

class _IcerikSayfasiState extends State<IcerikSayfasi> {
  List<Map<String, dynamic>> icerikler = [];
  bool yukleniyor = true;
  String aramaMetni = '';
  SiralamaTuru siralama = SiralamaTuru.eklenmeYeni;

  @override
  void initState() {
    super.initState();
    verileriYukle();
  }

  Future<void> verileriYukle() async {
    if (mounted) setState(() => yukleniyor = true);
    try {
      final liste = await ArsivDeposu.kategoriOku(widget.tur, widget.baslik);
      if (!mounted) return;
      setState(() {
        icerikler = liste;
        yukleniyor = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => yukleniyor = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Kayıtlar yüklenemedi: $e')),
      );
    }
  }

  Future<void> icerikEkle() async {
    final sonuc = await Navigator.push<Map<String, dynamic>>(
      context,
      sinematikGecis(
        IcerikAramaSayfasi(tur: widget.tur, kategori: widget.baslik),
      ),
    );
    if (sonuc == null || !mounted) return;

    try {
      await ArsivDeposu.icerikEkle(
        widget.tur,
        sonuc['kategori']?.toString() ?? widget.baslik,
        sonuc,
      );
      if (!mounted) return;
      if (sonuc['kategori'] == widget.baslik) await verileriYukle();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('İçerik arşivine kaydedildi.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e.toString().contains('zaten kayıtlı')
                ? 'Bu içerik zaten kayıtlı.'
                : 'Kayıt yapılamadı: $e',
          ),
        ),
      );
    }
  }

  Future<void> icerikDuzenle(Map<String, dynamic> eskiIcerik) async {
    final sonuc = await Navigator.push<Map<String, dynamic>>(
      context,
      sinematikGecis(
        OzellestirmeSayfasi(
          sonuc: eskiIcerik,
          tur: widget.tur,
          kategori: widget.baslik,
          duzenleme: true,
        ),
      ),
    );
    if (sonuc == null || !mounted) return;

    try {
      await ArsivDeposu.icerikTasima(
        widget.tur,
        widget.baslik,
        sonuc['kategori']?.toString() ?? widget.baslik,
        sonuc,
      );
      if (!mounted) return;
      await verileriYukle();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Değişiklikler kaydedildi.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Düzenleme kaydedilemedi: $e')),
      );
    }
  }

  Future<void> icerikSil(Map<String, dynamic> icerik) async {
    final onay = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: kartAcik,
        title: const Text('İçerik silinsin mi?'),
        content: Text(
          '"${icerikAdi(icerik)}" arşivinden kaldırılacak.',
          style: const TextStyle(color: solukYazi),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Vazgeç'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: ElevatedButton.styleFrom(backgroundColor: netflixKirmizi),
            child: const Text('Evet, sil'),
          ),
        ],
      ),
    );
    if (onay != true || !mounted) return;

    try {
      await ArsivDeposu.icerikSil(widget.tur, widget.baslik, icerik['id']);
      if (!mounted) return;
      await verileriYukle();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('İçerik arşivden silindi.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Silme işlemi başarısız: $e')),
      );
    }
  }

  Future<void> detayAc(Map<String, dynamic> icerik) async {
    final islem = await showGeneralDialog<String>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Detay',
      barrierColor: Colors.black.withOpacity(0.86),
      transitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (_, __, ___) => DetayPenceresi(icerik: icerik),
      transitionBuilder: (context, anim, _, child) {
        final egrili = CurvedAnimation(
          parent: anim,
          curve: Curves.easeOutBack,
        );
        return FadeTransition(
          opacity: anim,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.92, end: 1).animate(egrili),
            child: child,
          ),
        );
      },
    );
    if (!mounted) return;
    if (islem == 'duzenle') {
      await icerikDuzenle(icerik);
    } else if (islem == 'sil') {
      await icerikSil(icerik);
    }
  }

  @override
  Widget build(BuildContext context) {
    final genislik = MediaQuery.of(context).size.width;
    final sutun = genislik >= 1100
        ? 6
        : genislik >= 800
            ? 5
            : genislik >= 550
                ? 4
                : 3;
    final gorunen = icerikleriFiltrele(
      icerikler,
      arama: aramaMetni,
      siralama: siralama,
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.baslik,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: yukleniyor
          ? const Center(
              child: CircularProgressIndicator(color: netflixKirmizi),
            )
          : Column(
              children: [
                IcerikAramaCubugu(
                  siralama: siralama,
                  sonucSayisi: gorunen.length,
                  toplamSayi: icerikler.length,
                  onArama: (v) => setState(() => aramaMetni = v),
                  onSiralama: (v) => setState(() => siralama = v),
                ),
                Expanded(
                  child: icerikler.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(30),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(
                                  Icons.movie_filter_outlined,
                                  color: altinVurgu,
                                  size: 52,
                                ),
                                const SizedBox(height: 20),
                                const Text(
                                  'Arşivin henüz boş.',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 9),
                                const Text(
                                  'İlk içeriğini ekleyerek koleksiyonunu oluşturmaya başla.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: solukYazi,
                                    fontSize: 12,
                                  ),
                                ),
                                const SizedBox(height: 22),
                                ElevatedButton.icon(
                                  onPressed: icerikEkle,
                                  icon: const Icon(Icons.add),
                                  label: const Text('İçerik ekle'),
                                ),
                              ],
                            ),
                          ),
                        )
                      : gorunen.isEmpty
                          ? const Center(
                              child: Text(
                                'Aramana uyan içerik yok.',
                                style: TextStyle(color: solukYazi),
                              ),
                            )
                          : GridView.builder(
                              padding: const EdgeInsets.fromLTRB(
                                15, 17, 15, 100,
                              ),
                              gridDelegate:
                                  SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: sutun,
                                childAspectRatio: 0.59,
                                crossAxisSpacing: 13,
                                mainAxisSpacing: 18,
                              ),
                              itemCount: gorunen.length,
                              itemBuilder: (context, index) {
                                final icerik = gorunen[index];
                                final benimPuanim =
                                    kullaniciPuaniOku(icerik);
                                return InkWell(
                                  borderRadius: BorderRadius.circular(11),
                                  onTap: () => detayAc(icerik),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        child: Container(
                                          width: double.infinity,
                                          decoration: BoxDecoration(
                                            borderRadius:
                                                BorderRadius.circular(11),
                                            boxShadow:
                                                kartGolgesi(vurgulu: true),
                                          ),
                                          child: Stack(
                                            fit: StackFit.expand,
                                            children: [
                                              ClipRRect(
                                                borderRadius:
                                                    BorderRadius.circular(11),
                                                child: PosterGorseli(
                                                  poster: icerik['poster']
                                                      ?.toString(),
                                                ),
                                              ),
                                              if (benimPuanim != null)
                                                Positioned(
                                                  top: 6,
                                                  right: 6,
                                                  child: PuanRozeti(
                                                    puan: benimPuanim,
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        icerikAdi(icerik),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 11,
                                        ),
                                      ),
                                      if (widget.tur == 'tv' &&
                                          widget.baslik ==
                                              'İzlemeye Devam Ettiklerim')
                                        Padding(
                                          padding:
                                              const EdgeInsets.only(top: 4),
                                          child: Text(
                                            'S${icerik['sezon']} • B${icerik['bolum']}',
                                            style: const TextStyle(
                                              color: altinVurgu,
                                              fontSize: 10,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                );
                              },
                            ),
                ),
              ],
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: icerikEkle,
        backgroundColor: netflixKirmizi,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add, color: altinVurgu),
        label: const Text(
          'İçerik ekle',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
    );
  }
}

// --------------------------------------------------
// DETAY PENCERESİ
// --------------------------------------------------

class DetayPenceresi extends StatelessWidget {
  final Map<String, dynamic> icerik;

  const DetayPenceresi({super.key, required this.icerik});

  @override
  Widget build(BuildContext context) {
    final devamEdiyor = icerik['tur'] == 'tv' &&
        icerik['kategori'] == 'İzlemeye Devam Ettiklerim';

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(
        horizontal: 20,
        vertical: 24,
      ),
      child: Container(
        constraints: BoxConstraints(
          maxWidth: 460,
          maxHeight: MediaQuery.of(context).size.height * 0.86,
        ),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF240B0E), kartRengi, arkaPlan],
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: altinVurgu.withOpacity(0.28)),
          boxShadow: kirmiziGolge(opacity: 0.35, blur: 28),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Align(
              alignment: Alignment.topRight,
              child: IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close, color: Colors.white70),
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(22, 0, 22, 22),
                child: Column(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: PosterGorseli(
                        poster: icerik['poster']?.toString(),
                        width: 145,
                        height: 210,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      icerikAdi(icerik),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    if ((icerik['orijinalIsim'] ?? '').toString().isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          icerik['orijinalIsim'].toString(),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: solukYazi,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    const SizedBox(height: 16),
                    Text(
                      '${icerik['puan'] ?? 0}/10 TMDB',
                      style: const TextStyle(
                        color: altinVurgu,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 20),
                    _DetayBilgiKarti(
                      baslik: 'KONU',
                      icerik: (icerik['konu'] ?? '').toString().isEmpty
                          ? 'Konu bilgisi bulunmuyor.'
                          : icerik['konu'].toString(),
                    ),
                    const SizedBox(height: 12),
                    _DetayBilgiKarti(
                      baslik: 'KATEGORİ',
                      icerik: icerik['kategori']?.toString() ?? '',
                    ),
                    const SizedBox(height: 12),
                    KisiselDegerlendirmeKarti(icerik: icerik),
                    if (devamEdiyor) ...[
                      const SizedBox(height: 12),
                      _DetayBilgiKarti(
                        baslik: 'DİZİ İLERLEMESİ',
                        icerik:
                            'Sezon ${icerik['sezon']} • Bölüm ${icerik['bolum']}',
                      ),
                    ],
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              final tur = (icerik['tur'] ?? 'movie').toString();
                              final eklendi = await EkOzellikDeposu.favoriDegistir(
                                tur, icerik,
                              );
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(eklendi ? 'Favorilerine eklendi.' : 'Favorilerinden çıkarıldı.')),
                              );
                            },
                            icon: const Icon(Icons.favorite_border_rounded),
                            label: const Text('Favoriye ekle'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              final tarih = await showDatePicker(
                                context: context,
                                initialDate: DateTime.now(),
                                firstDate: DateTime(1900),
                                lastDate: DateTime(2100),
                                builder: (context, child) => Theme(
                                  data: Theme.of(context).copyWith(colorScheme: Theme.of(context).colorScheme.copyWith(primary: netflixKirmizi)),
                                  child: child!,
                                ),
                              );
                              if (tarih == null) return;
                              await EkOzellikDeposu.izlemeKaydet((icerik['tur'] ?? 'movie').toString(), icerik, tarih);
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('İzleme günlüğüne eklendi.')));
                            },
                            icon: const Icon(Icons.event_available_rounded),
                            label: const Text('İzleme tarihi'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: () =>
                                Navigator.pop(context, 'duzenle'),
                            icon: const Icon(
                              Icons.edit_outlined,
                              size: 18,
                            ),
                            label: const Text('Düzenle'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: Colors.black,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: () => Navigator.pop(context, 'sil'),
                            icon: const Icon(
                              Icons.delete_outline,
                              size: 18,
                            ),
                            label: const Text('Sil'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: netflixKirmizi,
                              foregroundColor: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DetayBilgiKarti extends StatelessWidget {
  final String baslik;
  final String icerik;

  const _DetayBilgiKarti({
    required this.baslik,
    required this.icerik,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kartAcik.withOpacity(0.85),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: Colors.white.withOpacity(0.07)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            baslik,
            style: const TextStyle(
              color: altinVurgu,
              fontSize: 10,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.3,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            icerik,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 12,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

// --------------------------------------------------
// TMDB ARAMA
// --------------------------------------------------

class IcerikAramaSayfasi extends StatefulWidget {
  final String tur;
  final String kategori;

  const IcerikAramaSayfasi({
    super.key,
    required this.tur,
    required this.kategori,
  });

  @override
  State<IcerikAramaSayfasi> createState() => _IcerikAramaSayfasiState();
}

class _IcerikAramaSayfasiState extends State<IcerikAramaSayfasi> {
  final TextEditingController aramaController = TextEditingController();
  Timer? zamanlayici;
  List<dynamic> sonuclar = [];
  bool yukleniyor = false;
  String hataMesaji = '';
  int aramaKimligi = 0;

  @override
  void dispose() {
    zamanlayici?.cancel();
    aramaController.dispose();
    super.dispose();
  }

  void aramaYap(String kelime) {
    zamanlayici?.cancel();
    aramaKimligi++;

    if (kelime.trim().length < 2) {
      setState(() {
        sonuclar = [];
        hataMesaji = '';
        yukleniyor = false;
      });
      return;
    }

    setState(() {
      yukleniyor = true;
      hataMesaji = '';
    });

    final kimlik = aramaKimligi;

    zamanlayici = Timer(
      const Duration(milliseconds: 450),
      () => tmdbAra(kelime.trim(), kimlik),
    );
  }

  Future<void> tmdbAra(String kelime, int kimlik) async {
    try {
      final adres = Uri.https(
        'api.themoviedb.org',
        '/3/search/${widget.tur}',
        {
          'api_key': ApiAnahtari.tmdb,
          'language': 'tr-TR',
          'query': kelime,
          'include_adult': 'false',
        },
      );

      final cevap = await http.get(adres).timeout(
        const Duration(seconds: 15),
      );

      if (!mounted || kimlik != aramaKimligi) return;

      if (cevap.statusCode != 200) {
        throw Exception('TMDB bağlantı hatası: ${cevap.statusCode}');
      }

      final veri = jsonDecode(cevap.body);

      if (veri is! Map) {
        throw Exception('Geçersiz arama yanıtı.');
      }

      setState(() {
        sonuclar = veri['results'] is List ? veri['results'] : [];
        yukleniyor = false;
        hataMesaji = '';
      });
    } catch (_) {
      if (!mounted || kimlik != aramaKimligi) return;

      setState(() {
        yukleniyor = false;
        hataMesaji =
            'Arama yapılamadı. İnternet bağlantını ve API anahtarını kontrol et.';
      });
    }
  }

  Future<void> sonucSec(Map<String, dynamic> sonuc) async {
    final kayit = await Navigator.push<Map<String, dynamic>>(
      context,
      sinematikGecis(
        OzellestirmeSayfasi(
          sonuc: sonuc,
          tur: widget.tur,
          kategori: widget.kategori,
        ),
      ),
    );

    if (kayit != null && mounted) {
      Navigator.pop(context, kayit);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.tur == 'movie' ? 'Film keşfet' : 'Dizi keşfet'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 15),
            child: TextField(
              controller: aramaController,
              onChanged: aramaYap,
              decoration: InputDecoration(
                hintText: widget.tur == 'movie'
                    ? 'Film adı yaz...'
                    : 'Dizi adı yaz...',
                prefixIcon: const Icon(
                  Icons.search,
                  color: altinVurgu,
                ),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () {
                    aramaController.clear();
                    aramaYap('');
                  },
                ),
                filled: true,
                fillColor: kartRengi,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(11),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          if (yukleniyor)
            const Padding(
              padding: EdgeInsets.all(12),
              child: CircularProgressIndicator(color: netflixKirmizi),
            ),
          if (hataMesaji.isNotEmpty)
            Padding(
              padding: const EdgeInsets.all(15),
              child: Text(
                hataMesaji,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.redAccent),
              ),
            ),
          Expanded(
            child: sonuclar.isEmpty
                ? Center(
                    child: Text(
                      aramaController.text.length < 2
                          ? 'Aramak istediğin yapımın adını yaz.'
                          : yukleniyor
                              ? 'Sonuçlar aranıyor...'
                              : hataMesaji.isNotEmpty
                                  ? 'Arama sonuçları gösterilemiyor.'
                                  : 'Sonuç bulunamadı.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: solukYazi),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    itemCount: sonuclar.length,
                    itemBuilder: (context, index) {
                      final sonuc =
                          sonuclar[index] as Map<String, dynamic>;

                      final isim = widget.tur == 'movie'
                          ? sonuc['title'] ?? ''
                          : sonuc['name'] ?? '';

                      final orijinalIsim = widget.tur == 'movie'
                          ? sonuc['original_title'] ?? ''
                          : sonuc['original_name'] ?? '';

                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        decoration: BoxDecoration(
                          color: kartRengi,
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: ListTile(
                          leading: ClipRRect(
                            borderRadius: BorderRadius.circular(7),
                            child: PosterGorseli(
                              poster: sonuc['poster_path']?.toString(),
                              width: 48,
                              height: 68,
                            ),
                          ),
                          title: Text(
                            isim.toString(),
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          subtitle: Text(
                            orijinalIsim.toString(),
                            style: const TextStyle(
                              color: solukYazi,
                              fontSize: 11,
                            ),
                          ),
                          trailing: const Icon(
                            Icons.add_circle_outline,
                            color: altinVurgu,
                          ),
                          onTap: () => sonucSec(sonuc),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}


// --------------------------------------------------
// ÖZELLEŞTİRME VE GERÇEK SEZON/BÖLÜM SEÇİMİ
// --------------------------------------------------

class OzellestirmeSayfasi extends StatefulWidget {
  final Map<String, dynamic> sonuc;
  final String tur;
  final String kategori;
  final bool duzenleme;

  const OzellestirmeSayfasi({
    super.key,
    required this.sonuc,
    required this.tur,
    required this.kategori,
    this.duzenleme = false,
  });

  @override
  State<OzellestirmeSayfasi> createState() => _OzellestirmeSayfasiState();
}

class _OzellestirmeSayfasiState extends State<OzellestirmeSayfasi> {
  late TextEditingController isimController;
  late TextEditingController notController;
  late String secilenKategori;
  late List<String> kategoriler;

  int kullaniciPuani = 0;
  List<Map<String, dynamic>> sezonlar = [];
  List<Map<String, dynamic>> bolumler = [];
  int? secilenSezon;
  int? secilenBolum;
  bool sezonlarYukleniyor = false;
  bool bolumlerYukleniyor = false;
  String sezonHata = '';
  String bolumHata = '';
  int bolumIstekKimligi = 0;

  @override
  void initState() {
    super.initState();
    kategoriler = widget.tur == 'movie'
        ? filmKategorileri
        : diziKategorileri;

    final eskiKategori = widget.sonuc['kategori']?.toString();
    secilenKategori = widget.duzenleme &&
            eskiKategori != null &&
            kategoriler.contains(eskiKategori)
        ? eskiKategori
        : widget.kategori;

    final isim = widget.duzenleme
        ? widget.sonuc['ozelIsim']
        : widget.tur == 'movie'
            ? widget.sonuc['title']
            : widget.sonuc['name'];
    isimController = TextEditingController(text: isim?.toString() ?? '');
    notController = TextEditingController(
      text: (widget.sonuc['not'] ?? '').toString(),
    );
    kullaniciPuani =
        (kullaniciPuaniOku(widget.sonuc)?.round() ?? 0).clamp(0, 10).toInt();

    secilenSezon =
        int.tryParse('${widget.sonuc['sezon'] ?? 1}') ?? 1;
    secilenBolum =
        int.tryParse('${widget.sonuc['bolum'] ?? 1}') ?? 1;

    if (devamEdiyor) sezonlariYukle();
  }

  bool get devamEdiyor =>
      widget.tur == 'tv' &&
      secilenKategori == 'İzlemeye Devam Ettiklerim';

  @override
  void dispose() {
    isimController.dispose();
    notController.dispose();
    super.dispose();
  }

  Future<void> sezonlariYukle() async {
    if (widget.tur != 'tv' || !mounted) return;
    setState(() {
      sezonlarYukleniyor = true;
      sezonHata = '';
    });
    try {
      final id = widget.sonuc['id'];
      final veri = await tmdbGet('/3/tv/$id');
      final liste = (veri['seasons'] as List? ?? [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .where((e) {
            final no = int.tryParse('${e['season_number'] ?? 0}') ?? 0;
            return no > 0;
          })
          .toList()
        ..sort((a, b) {
          final noA = int.tryParse('${a['season_number']}') ?? 0;
          final noB = int.tryParse('${b['season_number']}') ?? 0;
          return noA.compareTo(noB);
        });

      if (!mounted) return;
      setState(() {
        sezonlar = liste;
        sezonlarYukleniyor = false;
        if (sezonlar.isEmpty) {
          secilenSezon = null;
          secilenBolum = null;
        } else if (!sezonlar.any(
          (e) => int.tryParse('${e['season_number']}') == secilenSezon,
        )) {
          secilenSezon =
              int.tryParse('${sezonlar.first['season_number']}');
        }
      });
      if (secilenSezon != null) await bolumleriYukle(secilenSezon!);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        sezonlarYukleniyor = false;
        sezonHata =
            'Sezon bilgileri alınamadı. İnternet bağlantını kontrol et.';
      });
    }
  }

  Future<void> bolumleriYukle(int sezonNo) async {
    final istekKimligi = ++bolumIstekKimligi;
    if (!mounted) return;
    setState(() {
      bolumlerYukleniyor = true;
      bolumler = [];
      bolumHata = '';
    });
    try {
      final id = widget.sonuc['id'];
      final veri = await tmdbGet('/3/tv/$id/season/$sezonNo');
      final liste = (veri['episodes'] as List? ?? [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      if (!mounted || istekKimligi != bolumIstekKimligi) return;
      setState(() {
        bolumler = liste;
        bolumlerYukleniyor = false;
        if (bolumler.isEmpty) {
          secilenBolum = null;
        } else if (!bolumler.any(
          (e) => int.tryParse('${e['episode_number']}') == secilenBolum,
        )) {
          secilenBolum =
              int.tryParse('${bolumler.first['episode_number']}');
        }
      });
    } catch (_) {
      if (!mounted || istekKimligi != bolumIstekKimligi) return;
      setState(() {
        bolumlerYukleniyor = false;
        bolumler = [];
        bolumHata = 'Bölüm bilgileri alınamadı. Tekrar deneyebilirsin.';
      });
    }
  }

  void kaydet() {
    if (isimController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Lütfen bir isim gir.')),
      );
      return;
    }
    if (devamEdiyor &&
        (secilenSezon == null || secilenBolum == null)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Lütfen geçerli bir sezon ve bölüm seç.'),
        ),
      );
      return;
    }

    final kayit = <String, dynamic>{
      'id': widget.sonuc['id'],
      'ozelIsim': isimController.text.trim(),
      'orijinalIsim': widget.duzenleme
          ? widget.sonuc['orijinalIsim']
          : widget.tur == 'movie'
              ? widget.sonuc['original_title']
              : widget.sonuc['original_name'],
      'poster': widget.duzenleme
          ? widget.sonuc['poster']
          : widget.sonuc['poster_path'],
      'puan': widget.sonuc['puan'] ??
          widget.sonuc['vote_average'] ??
          0,
      'konu': widget.sonuc['konu'] ??
          widget.sonuc['overview'] ??
          '',
      'kategori': secilenKategori,
      'sezon': devamEdiyor ? secilenSezon : 1,
      'bolum': devamEdiyor ? secilenBolum : 1,
      'tur': widget.tur,
      'kullaniciPuani': kullaniciPuani == 0 ? null : kullaniciPuani,
      'not': notController.text.trim(),
      'eklenmeTarihi': widget.sonuc['eklenmeTarihi'] ??
          DateTime.now().toIso8601String(),
    };
    Navigator.pop(context, kayit);
  }

  @override
  Widget build(BuildContext context) {
    final poster = widget.duzenleme
        ? widget.sonuc['poster']
        : widget.sonuc['poster_path'];
    final isim = widget.tur == 'movie'
        ? widget.sonuc['title'] ?? widget.sonuc['ozelIsim']
        : widget.sonuc['name'] ?? widget.sonuc['ozelIsim'];

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.duzenleme ? 'İçeriği düzenle' : 'İçeriği özelleştir',
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Center(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: PosterGorseli(
                poster: poster?.toString(),
                width: 145,
                height: 205,
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            isim?.toString() ?? '',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 30),
          const _FormBasligi('ÖZEL İSİM'),
          const SizedBox(height: 9),
          TextField(
            controller: isimController,
            decoration: _formDekorasyonu('İçeriğe istediğin ismi ver'),
          ),
          const SizedBox(height: 24),
          const _FormBasligi('KATEGORİ'),
          const SizedBox(height: 9),
          DropdownButtonFormField<String>(
            value: secilenKategori,
            dropdownColor: kartAcik,
            decoration: _formDekorasyonu('Kategori seç'),
            items: kategoriler.map((kategori) {
              return DropdownMenuItem(
                value: kategori,
                child: Text(kategori),
              );
            }).toList(),
            onChanged: (deger) {
              if (deger == null) return;
              final oncekiDevam = devamEdiyor;
              setState(() {
                secilenKategori = deger;
                if (deger != 'İzlemeye Devam Ettiklerim') {
                  bolumlerYukleniyor = false;
                  bolumHata = '';
                }
              });
              if (widget.tur == 'tv' &&
                  deger == 'İzlemeye Devam Ettiklerim' &&
                  !oncekiDevam) {
                if (sezonlar.isEmpty && !sezonlarYukleniyor) {
                  sezonlariYukle();
                } else if (secilenSezon != null &&
                    bolumler.isEmpty &&
                    !bolumlerYukleniyor) {
                  bolumleriYukle(secilenSezon!);
                }
              }
            },
          ),
          if (devamEdiyor) ...[
            const SizedBox(height: 24),
            const _FormBasligi('DİZİ İLERLEMESİ'),
            const SizedBox(height: 12),
            if (sezonlarYukleniyor)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: CircularProgressIndicator(color: netflixKirmizi),
                ),
              )
            else if (sezonHata.isNotEmpty)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    sezonHata,
                    style: const TextStyle(color: Colors.redAccent),
                  ),
                  TextButton.icon(
                    onPressed: sezonlariYukle,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Tekrar dene'),
                  ),
                ],
              )
            else if (sezonlar.isEmpty)
              const Text(
                'Bu dizi için sezon bilgisi bulunamadı.',
                style: TextStyle(color: solukYazi),
              )
            else ...[
              const Text(
                'Sezon',
                style: TextStyle(color: solukYazi, fontSize: 12),
              ),
              const SizedBox(height: 7),
              DropdownButtonFormField<int>(
                value: secilenSezon,
                dropdownColor: kartAcik,
                decoration: _formDekorasyonu('Sezon seç'),
                items: sezonlar.map((sezon) {
                  final no =
                      int.tryParse('${sezon['season_number']}') ?? 0;
                  final adi = (sezon['name'] ?? 'Sezon $no').toString();
                  return DropdownMenuItem<int>(
                    value: no,
                    child: Text(adi),
                  );
                }).toList(),
                onChanged: (deger) {
                  if (deger == null) return;
                  setState(() {
                    secilenSezon = deger;
                    secilenBolum = null;
                  });
                  bolumleriYukle(deger);
                },
              ),
              const SizedBox(height: 18),
              const Text(
                'Bölüm',
                style: TextStyle(color: solukYazi, fontSize: 12),
              ),
              const SizedBox(height: 7),
              if (bolumlerYukleniyor)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(12),
                    child: CircularProgressIndicator(color: netflixKirmizi),
                  ),
                )
              else if (bolumHata.isNotEmpty)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      bolumHata,
                      style: const TextStyle(color: Colors.redAccent),
                    ),
                    TextButton.icon(
                      onPressed: secilenSezon == null
                          ? null
                          : () => bolumleriYukle(secilenSezon!),
                      icon: const Icon(Icons.refresh),
                      label: const Text('Tekrar dene'),
                    ),
                  ],
                )
              else if (bolumler.isEmpty)
                const Text(
                  'Bu sezon için bölüm bilgisi bulunamadı.',
                  style: TextStyle(color: solukYazi),
                )
              else
                DropdownButtonFormField<int>(
                  value: secilenBolum,
                  dropdownColor: kartAcik,
                  decoration: _formDekorasyonu('Bölüm seç'),
                  items: bolumler.map((bolum) {
                    final no =
                        int.tryParse('${bolum['episode_number']}') ?? 0;
                    final adi = (bolum['name'] ?? 'Bölüm $no').toString();
                    return DropdownMenuItem<int>(
                      value: no,
                      child: Text(
                        '$no. Bölüm - $adi',
                        overflow: TextOverflow.ellipsis,
                      ),
                    );
                  }).toList(),
                  onChanged: (deger) {
                    if (deger != null) {
                      setState(() => secilenBolum = deger);
                    }
                  },
                ),
            ],
          ],
          const SizedBox(height: 24),
          const _FormBasligi('PUANIM'),
          const SizedBox(height: 9),
          PuanSecici(
            puan: kullaniciPuani,
            onChanged: (v) => setState(() => kullaniciPuani = v),
          ),
          const SizedBox(height: 20),
          const _FormBasligi('NOTUM'),
          const SizedBox(height: 9),
          TextField(
            controller: notController,
            maxLines: 4,
            maxLength: 300,
            decoration: _formDekorasyonu(
              'Bu yapım hakkında ne düşünüyorsun?',
            ),
          ),
          const SizedBox(height: 32),
          SizedBox(
            height: 52,
            child: ElevatedButton.icon(
              onPressed: kaydet,
              icon: const Icon(Icons.check_rounded, color: altinVurgu),
              label: Text(
                widget.duzenleme
                    ? 'Değişiklikleri kaydet'
                    : 'Arşivime kaydet',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: netflixKirmizi,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}


class _FormBasligi extends StatelessWidget {
  final String baslik;

  const _FormBasligi(this.baslik);

  @override
  Widget build(BuildContext context) {
    return Text(
      baslik,
      style: const TextStyle(
        color: altinVurgu,
        fontSize: 11,
        fontWeight: FontWeight.bold,
        letterSpacing: 1.5,
      ),
    );
  }
}

InputDecoration _formDekorasyonu(String ipucu) {
  return InputDecoration(
    hintText: ipucu,
    filled: true,
    fillColor: kartRengi,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide.none,
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(
        color: Colors.white.withOpacity(0.08),
      ),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(
        color: altinVurgu,
        width: 1.4,
      ),
    ),
  );
}
