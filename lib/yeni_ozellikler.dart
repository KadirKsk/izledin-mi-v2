// --------------------------------------------------
// İZLEDİN Mİ? - YENİ ÖZELLİKLER
// Kullanıcı puanı, arama + sıralama, istatistik sayfası
// Bu dosyayı main.dart ile aynı klasöre (lib/) koy.
// --------------------------------------------------

part of 'main.dart';

// --------------------------------------------------
// ARAMA VE SIRALAMA
// --------------------------------------------------

enum SiralamaTuru {
  eklenmeYeni,
  eklenmeEski,
  isimAZ,
  isimZA,
  tmdbPuani,
  benimPuanim,
}

extension SiralamaTuruEtiketi on SiralamaTuru {
  String get etiket {
    switch (this) {
      case SiralamaTuru.eklenmeYeni:
        return 'En son eklenen';
      case SiralamaTuru.eklenmeEski:
        return 'İlk eklenen';
      case SiralamaTuru.isimAZ:
        return 'İsim (A → Z)';
      case SiralamaTuru.isimZA:
        return 'İsim (Z → A)';
      case SiralamaTuru.tmdbPuani:
        return 'TMDB puanı';
      case SiralamaTuru.benimPuanim:
        return 'Benim puanım';
    }
  }

  IconData get ikon {
    switch (this) {
      case SiralamaTuru.eklenmeYeni:
      case SiralamaTuru.eklenmeEski:
        return Icons.schedule_rounded;
      case SiralamaTuru.isimAZ:
      case SiralamaTuru.isimZA:
        return Icons.sort_by_alpha_rounded;
      case SiralamaTuru.tmdbPuani:
        return Icons.public_rounded;
      case SiralamaTuru.benimPuanim:
        return Icons.star_rounded;
    }
  }
}

/// Türkçe karakterleri sadeleştirir: "Şeref" aranırken "seref" de bulunur.
String aramaIcinSadelestir(String metin) {
  const harita = <String, String>{
    'İ': 'i',
    'I': 'i',
    'ı': 'i',
    'Ş': 's',
    'ş': 's',
    'Ğ': 'g',
    'ğ': 'g',
    'Ü': 'u',
    'ü': 'u',
    'Ö': 'o',
    'ö': 'o',
    'Ç': 'c',
    'ç': 'c',
  };

  final sb = StringBuffer();
  for (final rune in metin.runes) {
    final harf = String.fromCharCode(rune);
    sb.write(harita[harf] ?? harf.toLowerCase());
  }
  return sb.toString().trim();
}

/// Kullanıcının verdiği puan (1-10). Puanlanmamışsa null döner.
double? kullaniciPuaniOku(Map<String, dynamic> icerik) {
  final ham = icerik['kullaniciPuani'];
  if (ham == null) return null;
  final deger = double.tryParse(ham.toString());
  if (deger == null || deger <= 0) return null;
  return deger;
}

double tmdbPuaniOku(Map<String, dynamic> icerik) {
  return double.tryParse('${icerik['puan'] ?? 0}') ?? 0;
}

List<Map<String, dynamic>> icerikleriFiltrele(
  List<Map<String, dynamic>> kaynak, {
  String arama = '',
  SiralamaTuru siralama = SiralamaTuru.eklenmeYeni,
}) {
  final kelime = aramaIcinSadelestir(arama);
  final liste = <MapEntry<int, Map<String, dynamic>>>[];

  for (var i = 0; i < kaynak.length; i++) {
    final icerik = kaynak[i];

    if (kelime.isNotEmpty) {
      final aranan = aramaIcinSadelestir(
        '${icerikAdi(icerik)} ${icerik['orijinalIsim'] ?? ''}',
      );
      if (!aranan.contains(kelime)) continue;
    }

    liste.add(MapEntry(i, icerik));
  }

  String tarih(Map<String, dynamic> e) =>
      (e['eklenmeTarihi'] ?? '').toString();

  int karsilastir(
    MapEntry<int, Map<String, dynamic>> a,
    MapEntry<int, Map<String, dynamic>> b,
  ) {
    int sonuc;

    switch (siralama) {
      case SiralamaTuru.eklenmeYeni:
        sonuc = tarih(b.value).compareTo(tarih(a.value));
        break;
      case SiralamaTuru.eklenmeEski:
        sonuc = tarih(a.value).compareTo(tarih(b.value));
        break;
      case SiralamaTuru.isimAZ:
        sonuc = aramaIcinSadelestir(icerikAdi(a.value))
            .compareTo(aramaIcinSadelestir(icerikAdi(b.value)));
        break;
      case SiralamaTuru.isimZA:
        sonuc = aramaIcinSadelestir(icerikAdi(b.value))
            .compareTo(aramaIcinSadelestir(icerikAdi(a.value)));
        break;
      case SiralamaTuru.tmdbPuani:
        sonuc = tmdbPuaniOku(b.value).compareTo(tmdbPuaniOku(a.value));
        break;
      case SiralamaTuru.benimPuanim:
        sonuc = (kullaniciPuaniOku(b.value) ?? 0)
            .compareTo(kullaniciPuaniOku(a.value) ?? 0);
        break;
    }

    if (sonuc != 0) return sonuc;

    // Eşitlikte kayıt sırası korunur (listeyi her seferinde aynı tutar).
    return siralama == SiralamaTuru.eklenmeYeni
        ? b.key.compareTo(a.key)
        : a.key.compareTo(b.key);
  }

  liste.sort(karsilastir);
  return liste.map((e) => e.value).toList();
}

// --------------------------------------------------
// PUAN WIDGET'LARI
// --------------------------------------------------

/// 1-10 arası yıldız seçici. Seçili yıldıza tekrar dokununca puan silinir.
class PuanSecici extends StatelessWidget {
  final int puan;
  final ValueChanged<int> onChanged;

  const PuanSecici({
    super.key,
    required this.puan,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: Text(
                puan == 0 ? 'Henüz puanlamadın' : '$puan / 10',
                key: ValueKey(puan),
                style: TextStyle(
                  color: puan == 0 ? solukYazi : altinVurgu,
                  fontWeight: FontWeight.w800,
                  fontSize: puan == 0 ? 12 : 20,
                ),
              ),
            ),
            const Spacer(),
            if (puan > 0)
              TextButton(
                onPressed: () => onChanged(0),
                child: const Text(
                  'Temizle',
                  style: TextStyle(color: solukYazi, fontSize: 12),
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        Row(
          children: List.generate(10, (i) {
            final no = i + 1;
            final dolu = no <= puan;

            return Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onChanged(puan == no ? 0 : no),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: FittedBox(
                    child: AnimatedScale(
                      scale: dolu ? 1.0 : 0.88,
                      duration: const Duration(milliseconds: 160),
                      child: Icon(
                        dolu
                            ? Icons.star_rounded
                            : Icons.star_outline_rounded,
                        color: dolu ? altinVurgu : Colors.white24,
                        size: 30,
                      ),
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
      ],
    );
  }
}

/// Poster köşesine konan küçük puan rozeti.
class PuanRozeti extends StatelessWidget {
  final double puan;

  const PuanRozeti({super.key, required this.puan});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.78),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: altinVurgu.withOpacity(0.55)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.star_rounded, color: altinVurgu, size: 12),
          const SizedBox(width: 3),
          Text(
            puan.toStringAsFixed(puan % 1 == 0 ? 0 : 1),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

/// Detay penceresine eklenecek "Benim puanım ve notum" bölümü.
class KisiselDegerlendirmeKarti extends StatelessWidget {
  final Map<String, dynamic> icerik;

  const KisiselDegerlendirmeKarti({super.key, required this.icerik});

  @override
  Widget build(BuildContext context) {
    final puan = kullaniciPuaniOku(icerik);
    final not = (icerik['not'] ?? '').toString().trim();

    if (puan == null && not.isEmpty) return const SizedBox.shrink();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: altinVurgu.withOpacity(0.08),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: altinVurgu.withOpacity(0.30)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'BENİM DEĞERLENDİRMEM',
            style: TextStyle(
              color: altinVurgu,
              fontSize: 10,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.3,
            ),
          ),
          if (puan != null) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                ...List.generate(10, (i) {
                  return Icon(
                    i < puan ? Icons.star_rounded : Icons.star_outline_rounded,
                    color: i < puan ? altinVurgu : Colors.white24,
                    size: 17,
                  );
                }),
                const SizedBox(width: 8),
                Text(
                  '${puan.toStringAsFixed(0)}/10',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ],
          if (not.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              not,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 12,
                height: 1.5,
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// --------------------------------------------------
// ARAMA + SIRALAMA ÇUBUĞU
// --------------------------------------------------

class IcerikAramaCubugu extends StatefulWidget {
  final SiralamaTuru siralama;
  final int sonucSayisi;
  final int toplamSayi;
  final ValueChanged<String> onArama;
  final ValueChanged<SiralamaTuru> onSiralama;

  const IcerikAramaCubugu({
    super.key,
    required this.siralama,
    required this.sonucSayisi,
    required this.toplamSayi,
    required this.onArama,
    required this.onSiralama,
  });

  @override
  State<IcerikAramaCubugu> createState() => _IcerikAramaCubuguState();
}

class _IcerikAramaCubuguState extends State<IcerikAramaCubugu> {
  final TextEditingController controller = TextEditingController();
  Timer? _aramaZamanlayici;

  @override
  void dispose() {
    _aramaZamanlayici?.cancel();
    controller.dispose();
    super.dispose();
  }

  void _aramaGeciktir(String metin) {
    _aramaZamanlayici?.cancel();
    _aramaZamanlayici = Timer(const Duration(milliseconds: 180), () {
      if (mounted) widget.onArama(metin);
    });
  }

  @override
  Widget build(BuildContext context) {
    final filtreli = widget.sonucSayisi != widget.toplamSayi;

    return Padding(
      padding: const EdgeInsets.fromLTRB(15, 12, 15, 0),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  onChanged: (v) {
                    setState(() {});
                    _aramaGeciktir(v);
                  },
                  decoration: InputDecoration(
                    hintText: 'Arşivinde ara...',
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      color: altinVurgu,
                    ),
                    suffixIcon: controller.text.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.close_rounded, size: 20),
                            onPressed: () {
                              controller.clear();
                              _aramaZamanlayici?.cancel();
                              setState(() {});
                              widget.onArama('');
                            },
                          ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              PopupMenuButton<SiralamaTuru>(
                tooltip: 'Sırala',
                color: kartAcik,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                onSelected: widget.onSiralama,
                itemBuilder: (context) {
                  return SiralamaTuru.values.map((tur) {
                    final secili = tur == widget.siralama;
                    return PopupMenuItem<SiralamaTuru>(
                      value: tur,
                      child: Row(
                        children: [
                          Icon(
                            tur.ikon,
                            size: 19,
                            color: secili ? altinVurgu : solukYazi,
                          ),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Text(
                              tur.etiket,
                              style: TextStyle(
                                fontWeight: secili
                                    ? FontWeight.w800
                                    : FontWeight.normal,
                                color: secili ? altinVurgu : Colors.white,
                              ),
                            ),
                          ),
                          if (secili)
                            const Icon(
                              Icons.check_rounded,
                              size: 18,
                              color: altinVurgu,
                            ),
                        ],
                      ),
                    );
                  }).toList();
                },
                child: Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: kartRengi,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: altinVurgu.withOpacity(0.35),
                    ),
                  ),
                  child: const Icon(
                    Icons.tune_rounded,
                    color: altinVurgu,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          Row(
            children: [
              Icon(widget.siralama.ikon, size: 13, color: solukYazi),
              const SizedBox(width: 6),
              Text(
                widget.siralama.etiket,
                style: const TextStyle(color: solukYazi, fontSize: 11),
              ),
              const Spacer(),
              Text(
                filtreli
                    ? '${widget.sonucSayisi} / ${widget.toplamSayi} sonuç'
                    : '${widget.toplamSayi} içerik',
                style: TextStyle(
                  color: filtreli ? altinVurgu : solukYazi,
                  fontSize: 11,
                  fontWeight: filtreli ? FontWeight.bold : FontWeight.normal,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// --------------------------------------------------

// --------------------------------------------------
// YEDEKLEME / GERİ YÜKLEME
// --------------------------------------------------

class ArsivYedekleme {
  static Future<void> panelAc(BuildContext context) async {
    final controller = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: kartAcik,
        title: const Text('Arşiv yedekleme'),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Yedeğini panoya kopyalayabilir veya daha önce aldığın '
                  'JSON yedeğini aşağıya yapıştırarak geri yükleyebilirsin.',
                  style: TextStyle(color: solukYazi, fontSize: 13),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: controller,
                  minLines: 4,
                  maxLines: 8,
                  decoration: const InputDecoration(
                    hintText: 'Geri yüklemek için yedek metnini buraya yapıştır',
                    alignLabelWithHint: true,
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              try {
                final arsiv = await ArsivDeposu.tumunuOku();
                final yedek = <String, dynamic>{
                  'arsiv': arsiv,
                  'ekOzellikler': await EkOzellikDeposu.tumunuYedekle(),
                };
                await Clipboard.setData(ClipboardData(text: jsonEncode(yedek)));
                if (!dialogContext.mounted) return;
                Navigator.pop(dialogContext);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Yedek panoya kopyalandı.')),
                );
              } catch (e) {
                if (!dialogContext.mounted) return;
                ScaffoldMessenger.of(dialogContext).showSnackBar(
                  SnackBar(content: Text('Yedek oluşturulamadı: $e')),
                );
              }
            },
            child: const Text('Yedeği kopyala'),
          ),
          FilledButton(
            onPressed: () async {
              final metin = controller.text.trim();
              if (metin.isEmpty) return;
              final onay = await showDialog<bool>(
                context: dialogContext,
                builder: (onayContext) => AlertDialog(
                  backgroundColor: kartAcik,
                  title: const Text('Arşiv değiştirilsin mi?'),
                  content: const Text(
                    'Geri yükleme mevcut arşivinin üzerine yazacak. '
                    'Önce mevcut arşivinin yedeğini almanı öneririz.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(onayContext, false),
                      child: const Text('Vazgeç'),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(onayContext, true),
                      child: const Text('Geri yükle'),
                    ),
                  ],
                ),
              );
              if (onay != true) return;
              try {
                final decoded = jsonDecode(metin);
                if (decoded is! Map) {
                  throw const FormatException('Yedek biçimi geçersiz.');
                }
                final arsivVerisi = decoded['arsiv'] is Map
                    ? Map<String, dynamic>.from(decoded['arsiv'] as Map)
                    : Map<String, dynamic>.from(decoded);
                final prefs = await SharedPreferences.getInstance();
                final basarili = await prefs.setString(
                  ArsivDeposu.anahtar,
                  jsonEncode(arsivVerisi),
                );
                if (!basarili) throw Exception('Yedek kaydedilemedi.');
                if (decoded['ekOzellikler'] is Map) {
                  await EkOzellikDeposu.yedektenYukle(
                    Map<String, dynamic>.from(decoded['ekOzellikler'] as Map),
                  );
                }
                ArsivDeposu.onbellekSifirla();
                if (!dialogContext.mounted) return;
                Navigator.pop(dialogContext);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Arşiv başarıyla geri yüklendi.')),
                );
              } catch (e) {
                if (!dialogContext.mounted) return;
                ScaffoldMessenger.of(dialogContext).showSnackBar(
                  SnackBar(content: Text('Yedek okunamadı: $e')),
                );
              }
            },
            child: const Text('Geri yükle'),
          ),
        ],
      ),
    );
    controller.dispose();
  }
}

// İSTATİSTİK HESAPLAMA
// --------------------------------------------------

class ArsivOzeti {
  final int toplam;
  final int filmSayisi;
  final int diziSayisi;
  final int filmIzlenen;
  final int filmIzlenecek;
  final int diziIzlenen;
  final int diziIzlenecek;
  final int diziDevamEden;
  final int puanlanan;
  final double? ortalamaPuanim;
  final double ortalamaTmdb;
  final List<int> dagilim; // 10 elemanlı: 1..10 puanlarının sayısı
  final List<Map<String, dynamic>> enIyiler;

  const ArsivOzeti({
    required this.toplam,
    required this.filmSayisi,
    required this.diziSayisi,
    required this.filmIzlenen,
    required this.filmIzlenecek,
    required this.diziIzlenen,
    required this.diziIzlenecek,
    required this.diziDevamEden,
    required this.puanlanan,
    required this.ortalamaPuanim,
    required this.ortalamaTmdb,
    required this.dagilim,
    required this.enIyiler,
  });

  static ArsivOzeti hesapla(List<Map<String, dynamic>> tumu) {
    int say(String tur, String kategori) => tumu
        .where((e) => e['_tur'] == tur && e['kategori'] == kategori)
        .length;

    final puanlilar =
        tumu.where((e) => kullaniciPuaniOku(e) != null).toList();

    final dagilim = List<int>.filled(10, 0);
    var puanToplami = 0.0;

    for (final e in puanlilar) {
      final p = kullaniciPuaniOku(e)!;
      puanToplami += p;
      final index = (p.round() - 1).clamp(0, 9).toInt();
      dagilim[index]++;
    }

    final tmdbliler = tumu.where((e) => tmdbPuaniOku(e) > 0).toList();
    final tmdbToplami =
        tmdbliler.fold<double>(0, (t, e) => t + tmdbPuaniOku(e));

    puanlilar.sort(
      (a, b) => kullaniciPuaniOku(b)!.compareTo(kullaniciPuaniOku(a)!),
    );

    return ArsivOzeti(
      toplam: tumu.length,
      filmSayisi: tumu.where((e) => e['_tur'] == 'movie').length,
      diziSayisi: tumu.where((e) => e['_tur'] == 'tv').length,
      filmIzlenen: say('movie', 'İzlediklerim'),
      filmIzlenecek: say('movie', 'İzleyeceklerim'),
      diziIzlenen: say('tv', 'İzlediklerim'),
      diziIzlenecek: say('tv', 'İzleyeceklerim'),
      diziDevamEden: say('tv', 'İzlemeye Devam Ettiklerim'),
      puanlanan: puanlilar.length,
      ortalamaPuanim:
          puanlilar.isEmpty ? null : puanToplami / puanlilar.length,
      ortalamaTmdb: tmdbliler.isEmpty ? 0 : tmdbToplami / tmdbliler.length,
      dagilim: dagilim,
      enIyiler: puanlilar.take(5).toList(),
    );
  }
}

// --------------------------------------------------
// İSTATİSTİK SAYFASI
// --------------------------------------------------

class IstatistikSayfasi extends StatefulWidget {
  const IstatistikSayfasi({super.key});

  @override
  State<IstatistikSayfasi> createState() => _IstatistikSayfasiState();
}

class _IstatistikSayfasiState extends State<IstatistikSayfasi> {
  ArsivOzeti? ozet;
  bool yukleniyor = true;
  bool hata = false;

  @override
  void initState() {
    super.initState();
    yukle();
  }

  Future<void> yukle() async {
    setState(() {
      yukleniyor = true;
      hata = false;
    });

    try {
      final istekler = <Future<List<Map<String, dynamic>>>>[
        for (final kategori in filmKategorileri)
          ArsivDeposu.kategoriOku('movie', kategori),
        for (final kategori in diziKategorileri)
          ArsivDeposu.kategoriOku('tv', kategori),
      ];
      final sonuclar = await Future.wait(istekler);
      final tumu = <Map<String, dynamic>>[];
      var sira = 0;

      for (final kategori in filmKategorileri) {
        for (final e in sonuclar[sira++]) {
          tumu.add({...e, '_tur': 'movie', 'kategori': kategori});
        }
      }
      for (final kategori in diziKategorileri) {
        for (final e in sonuclar[sira++]) {
          tumu.add({...e, '_tur': 'tv', 'kategori': kategori});
        }
      }

      if (!mounted) return;

      setState(() {
        ozet = ArsivOzeti.hesapla(tumu);
        yukleniyor = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        yukleniyor = false;
        hata = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('İstatistiklerim'),
        actions: [
          IconButton(
            tooltip: 'Yedekle / Geri yükle',
            onPressed: () async {
              await ArsivYedekleme.panelAc(context);
              if (mounted) yukle();
            },
            icon: const Icon(Icons.backup_outlined),
          ),
          IconButton(
            tooltip: 'Yenile',
            onPressed: yukle,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: _govde(),
    );
  }

  Widget _govde() {
    if (yukleniyor) {
      return const Center(
        child: CircularProgressIndicator(color: netflixKirmizi),
      );
    }

    final o = ozet;

    if (hata || o == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, color: altinVurgu, size: 46),
            const SizedBox(height: 14),
            const Text('İstatistikler hesaplanamadı.'),
            const SizedBox(height: 14),
            ElevatedButton(onPressed: yukle, child: const Text('Tekrar dene')),
          ],
        ),
      );
    }

    if (o.toplam == 0) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(30),
          child: Text(
            'İstatistik görmek için önce arşivine birkaç film veya dizi ekle.',
            textAlign: TextAlign.center,
            style: TextStyle(color: solukYazi),
          ),
        ),
      );
    }

    final enYuksek = o.dagilim.fold<int>(0, (m, e) => e > m ? e : m);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
      children: [
        _ozetKarti(o),
        const SizedBox(height: 18),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 1.55,
          children: [
            _IstatistikKutusu(
              baslik: 'İzlenen film',
              deger: '${o.filmIzlenen}',
              ikon: Icons.check_circle_outline,
              renk: altinVurgu,
            ),
            _IstatistikKutusu(
              baslik: 'İzlenecek film',
              deger: '${o.filmIzlenecek}',
              ikon: Icons.bookmark_outline,
              renk: netflixKirmizi,
            ),
            _IstatistikKutusu(
              baslik: 'İzlenen dizi',
              deger: '${o.diziIzlenen}',
              ikon: Icons.task_alt_rounded,
              renk: altinVurgu,
            ),
            _IstatistikKutusu(
              baslik: 'İzlenecek dizi',
              deger: '${o.diziIzlenecek}',
              ikon: Icons.bookmark_added_outlined,
              renk: netflixKirmizi,
            ),
            _IstatistikKutusu(
              baslik: 'Devam eden dizi',
              deger: '${o.diziDevamEden}',
              ikon: Icons.play_circle_outline,
              renk: altinVurgu,
            ),
            _IstatistikKutusu(
              baslik: 'Puanladığım',
              deger: '${o.puanlanan}',
              ikon: Icons.star_outline_rounded,
              renk: netflixKirmizi,
            ),
          ],
        ),
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(
              child: _ortalamaKutusu(
                'Ortalama puanım',
                o.ortalamaPuanim == null
                    ? '—'
                    : o.ortalamaPuanim!.toStringAsFixed(1),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _ortalamaKutusu(
                'Ortalama TMDB',
                o.ortalamaTmdb == 0 ? '—' : o.ortalamaTmdb.toStringAsFixed(1),
              ),
            ),
          ],
        ),
        const SizedBox(height: 28),
        const _FormBasligiKopya('PUAN DAĞILIMIM'),
        const SizedBox(height: 14),
        if (o.puanlanan == 0)
          const Text(
            'Henüz puan vermedin. Bir içeriği düzenleyip yıldız verebilirsin.',
            style: TextStyle(color: solukYazi, fontSize: 12),
          )
        else
          ...List.generate(10, (i) {
            final puan = 10 - i; // 10'dan 1'e doğru
            final sayi = o.dagilim[puan - 1];
            return _DagilimSatiri(
              puan: puan,
              sayi: sayi,
              oran: enYuksek == 0 ? 0 : sayi / enYuksek,
            );
          }),
        if (o.enIyiler.isNotEmpty) ...[
          const SizedBox(height: 28),
          const _FormBasligiKopya('EN YÜKSEK PUANLILARIM'),
          const SizedBox(height: 12),
          ...List.generate(o.enIyiler.length, (i) {
            return _EnIyiSatiri(sira: i + 1, icerik: o.enIyiler[i]);
          }),
        ],
      ],
    );
  }

  Widget _ozetKarti(ArsivOzeti o) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF6B0C13), Color(0xFF26080B), Color(0xFF101014)],
        ),
        border: Border.all(color: altinVurgu.withOpacity(0.25)),
        boxShadow: kirmiziGolge(opacity: 0.28, blur: 24),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'ARŞİVİNDE',
                  style: TextStyle(
                    color: altinVurgu,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.5,
                  ),
                ),
                const SizedBox(height: 6),
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: o.toplam.toDouble()),
                  duration: const Duration(milliseconds: 900),
                  curve: Curves.easeOutCubic,
                  builder: (context, deger, _) {
                    return Text(
                      deger.round().toString(),
                      style: const TextStyle(
                        fontSize: 54,
                        height: 1,
                        fontWeight: FontWeight.w900,
                      ),
                    );
                  },
                ),
                const SizedBox(height: 6),
                const Text(
                  'yapım kayıtlı',
                  style: TextStyle(color: Colors.white70, fontSize: 13),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              _kucukEtiket(Icons.movie_creation_outlined,
                  '${o.filmSayisi} film'),
              const SizedBox(height: 10),
              _kucukEtiket(Icons.live_tv_rounded, '${o.diziSayisi} dizi'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _kucukEtiket(IconData ikon, String metin) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.35),
        borderRadius: BorderRadius.circular(11),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(ikon, size: 16, color: altinVurgu),
          const SizedBox(width: 7),
          Text(
            metin,
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _ortalamaKutusu(String baslik, String deger) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kartRengi,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.07)),
        boxShadow: kartGolgesi(),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            baslik,
            style: const TextStyle(color: solukYazi, fontSize: 11),
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              const Icon(Icons.star_rounded, color: altinVurgu, size: 22),
              const SizedBox(width: 5),
              Text(
                deger,
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w900,
                  height: 1,
                ),
              ),
              const SizedBox(width: 4),
              const Text(
                '/10',
                style: TextStyle(color: solukYazi, fontSize: 11),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _IstatistikKutusu extends StatelessWidget {
  final String baslik;
  final String deger;
  final IconData ikon;
  final Color renk;

  const _IstatistikKutusu({
    required this.baslik,
    required this.deger,
    required this.ikon,
    required this.renk,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: kartRengi,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: renk.withOpacity(0.22)),
        boxShadow: kartGolgesi(),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Icon(ikon, color: renk, size: 24),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                deger,
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w900,
                  height: 1,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                baslik,
                style: const TextStyle(color: solukYazi, fontSize: 11),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DagilimSatiri extends StatelessWidget {
  final int puan;
  final int sayi;
  final double oran;

  const _DagilimSatiri({
    required this.puan,
    required this.sayi,
    required this.oran,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          SizedBox(
            width: 24,
            child: Text(
              '$puan',
              style: const TextStyle(
                color: altinVurgu,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
          ),
          Expanded(
            child: Container(
              height: 12,
              decoration: BoxDecoration(
                color: kartAcik,
                borderRadius: BorderRadius.circular(8),
              ),
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: oran),
                duration: const Duration(milliseconds: 700),
                curve: Curves.easeOutCubic,
                builder: (context, deger, _) {
                  return Align(
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: deger.clamp(0.0, 1.0).toDouble(),
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          gradient: const LinearGradient(
                            colors: [koyuKirmizi, netflixKirmizi],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          SizedBox(
            width: 30,
            child: Text(
              '$sayi',
              textAlign: TextAlign.right,
              style: const TextStyle(color: solukYazi, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

class _EnIyiSatiri extends StatelessWidget {
  final int sira;
  final Map<String, dynamic> icerik;

  const _EnIyiSatiri({required this.sira, required this.icerik});

  @override
  Widget build(BuildContext context) {
    final puan = kullaniciPuaniOku(icerik) ?? 0;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: kartRengi,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withOpacity(0.06)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 26,
            child: Text(
              '$sira',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: sira == 1 ? altinVurgu : solukYazi,
                fontWeight: FontWeight.w900,
                fontSize: 17,
              ),
            ),
          ),
          const SizedBox(width: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: PosterGorseli(
              poster: icerik['poster']?.toString(),
              width: 42,
              height: 60,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  icerikAdi(icerik),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  icerik['_tur'] == 'movie' ? 'Film' : 'Dizi',
                  style: const TextStyle(color: solukYazi, fontSize: 11),
                ),
              ],
            ),
          ),
          PuanRozeti(puan: puan),
        ],
      ),
    );
  }
}

/// main.dart içindeki _FormBasligi özel (alt çizgili) olduğu için
/// bu dosyada kendi kopyası kullanılır.
class _FormBasligiKopya extends StatelessWidget {
  final String baslik;

  const _FormBasligiKopya(this.baslik);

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

// --------------------------------------------------
// EK ÖZELLİKLER: FAVORİLER, ÖZEL LİSTELER VE İZLEME GÜNLÜĞÜ
// Veriler mevcut arşiv yapısına dokunmadan ayrı SharedPreferences alanında tutulur.
// --------------------------------------------------

class EkOzellikDeposu {
  static const String _anahtar = 'izledinmi_ek_ozellikler_v1';
  static Future<Map<String, dynamic>> _oku() async {
    final prefs = await SharedPreferences.getInstance();
    final ham = prefs.getString(_anahtar);
    if (ham == null || ham.isEmpty) return <String, dynamic>{};
    try {
      final veri = jsonDecode(ham);
      return veri is Map ? Map<String, dynamic>.from(veri) : <String, dynamic>{};
    } catch (_) {
      return <String, dynamic>{};
    }
  }

  static Future<void> _kaydet(Map<String, dynamic> veri) async {
    final prefs = await SharedPreferences.getInstance();
    final ok = await prefs.setString(_anahtar, jsonEncode(veri));
    if (!ok) throw Exception('Ek özellikler kaydedilemedi.');
  }

  static String _kimlik(String tur, Map<String, dynamic> icerik) =>
      '$tur:${icerik['id'] ?? icerik['ozelIsim'] ?? ''}';

  static Future<Map<String, dynamic>> tumunuYedekle() => _oku();
  static Future<void> yedektenYukle(Map<String, dynamic> veri) => _kaydet(veri);

  static Future<List<Map<String, dynamic>>> favorileriOku() async {
    final veri = await _oku();
    final liste = veri['favoriler'];
    if (liste is! List) return [];
    return liste.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  }

  static Future<bool> favoriDegistir(String tur, Map<String, dynamic> icerik) async {
    final veri = await _oku();
    final liste = (veri['favoriler'] is List ? veri['favoriler'] as List : <dynamic>[])
        .whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    final kimlik = _kimlik(tur, icerik);
    final varMi = liste.any((e) => e['_kimlik'] == kimlik);
    if (varMi) {
      liste.removeWhere((e) => e['_kimlik'] == kimlik);
    } else {
      liste.add({...icerik, '_tur': tur, '_kimlik': kimlik});
    }
    veri['favoriler'] = liste;
    await _kaydet(veri);
    return !varMi;
  }

  static Future<void> izlemeKaydet(String tur, Map<String, dynamic> icerik, DateTime tarih) async {
    final veri = await _oku();
    final liste = (veri['izlemeGecmisi'] is List ? veri['izlemeGecmisi'] as List : <dynamic>[])
        .whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    liste.add({
      'tur': tur,
      'id': icerik['id'],
      'isim': icerikAdi(icerik),
      'poster': icerik['poster'],
      'tarih': DateTime(tarih.year, tarih.month, tarih.day).toIso8601String(),
    });
    liste.sort((a, b) => (b['tarih'] ?? '').toString().compareTo((a['tarih'] ?? '').toString()));
    veri['izlemeGecmisi'] = liste;
    await _kaydet(veri);
  }

  static Future<List<Map<String, dynamic>>> gecmisOku() async {
    final veri = await _oku();
    final liste = veri['izlemeGecmisi'];
    if (liste is! List) return [];
    return liste.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  }

  static Future<Map<String, List<Map<String, dynamic>>>> listeleriOku() async {
    final veri = await _oku();
    final ham = veri['ozelListeler'];
    final sonuc = <String, List<Map<String, dynamic>>>{};
    if (ham is Map) {
      for (final e in ham.entries) {
        if (e.value is List) {
          sonuc[e.key.toString()] = (e.value as List)
              .whereType<Map>().map((x) => Map<String, dynamic>.from(x)).toList();
        }
      }
    }
    return sonuc;
  }

  static Future<void> listeOlustur(String ad) async {
    final temiz = ad.trim();
    if (temiz.isEmpty) return;
    final veri = await _oku();
    final listeler = veri['ozelListeler'] is Map
        ? Map<String, dynamic>.from(veri['ozelListeler'] as Map)
        : <String, dynamic>{};
    if (listeler.containsKey(temiz)) throw Exception('Bu isimde bir liste zaten var.');
    listeler[temiz] = <dynamic>[];
    veri['ozelListeler'] = listeler;
    await _kaydet(veri);
  }

  static Future<void> listeyeEkle(String ad, String tur, Map<String, dynamic> icerik) async {
    final veri = await _oku();
    final listeler = veri['ozelListeler'] is Map
        ? Map<String, dynamic>.from(veri['ozelListeler'] as Map)
        : <String, dynamic>{};
    final liste = (listeler[ad] is List ? listeler[ad] as List : <dynamic>[])
        .whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    final kimlik = _kimlik(tur, icerik);
    if (!liste.any((e) => e['_kimlik'] == kimlik)) {
      liste.add({...icerik, '_tur': tur, '_kimlik': kimlik});
    }
    listeler[ad] = liste;
    veri['ozelListeler'] = listeler;
    await _kaydet(veri);
  }

  static Future<void> listedenCikar(String ad, String kimlik) async {
    final veri = await _oku();
    final listeler = Map<String, dynamic>.from(veri['ozelListeler'] as Map? ?? {});
    final liste = (listeler[ad] as List? ?? <dynamic>[]).whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e)).toList();
    liste.removeWhere((e) => e['_kimlik'] == kimlik);
    listeler[ad] = liste;
    veri['ozelListeler'] = listeler;
    await _kaydet(veri);
  }

  static Future<void> listeSil(String ad) async {
    final veri = await _oku();
    final listeler = Map<String, dynamic>.from(veri['ozelListeler'] as Map? ?? {});
    listeler.remove(ad);
    veri['ozelListeler'] = listeler;
    await _kaydet(veri);
  }
}

class EkOzelliklerSayfasi extends StatelessWidget {
  const EkOzelliklerSayfasi({super.key});

  void _git(BuildContext context, Widget sayfa) {
    Navigator.push(context, sinematikGecis(sayfa));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Koleksiyon araçlarım')),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          _EkOzellikKarti(
            baslik: 'Favorilerim', aciklama: 'Kalp bıraktığın film ve diziler',
            ikon: Icons.favorite_rounded, renk: netflixKirmizi,
            onTap: () => _git(context, const FavorilerSayfasi()),
          ),
          const SizedBox(height: 12),
          _EkOzellikKarti(
            baslik: 'Özel listelerim', aciklama: 'Kendi film ve dizi listelerini oluştur',
            ikon: Icons.playlist_add_check_rounded, renk: altinVurgu,
            onTap: () => _git(context, const OzelListelerSayfasi()),
          ),
          const SizedBox(height: 12),
          _EkOzellikKarti(
            baslik: 'İzleme günlüğüm', aciklama: 'İzlediğin tarihleri takvim ve geçmiş olarak gör',
            ikon: Icons.calendar_month_rounded, renk: const Color(0xFF61B5D8),
            onTap: () => _git(context, const IzlemeGunluguSayfasi()),
          ),
          const SizedBox(height: 20),
          const Text('İpucu: Bir içeriğin detay penceresinden onu favorilerine ekleyebilir veya izleme tarihini kaydedebilirsin.',
            style: TextStyle(color: solukYazi, height: 1.5, fontSize: 12)),
        ],
      ),
    );
  }
}

class _EkOzellikKarti extends StatelessWidget {
  final String baslik, aciklama;
  final IconData ikon;
  final Color renk;
  final VoidCallback onTap;
  const _EkOzellikKarti({required this.baslik, required this.aciklama, required this.ikon, required this.renk, required this.onTap});
  @override
  Widget build(BuildContext context) => Card(
    color: kartRengi, child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      leading: CircleAvatar(backgroundColor: renk.withOpacity(.15), child: Icon(ikon, color: renk)),
      title: Text(baslik, style: const TextStyle(fontWeight: FontWeight.bold)),
      subtitle: Text(aciklama, style: const TextStyle(color: solukYazi, fontSize: 12)),
      trailing: const Icon(Icons.chevron_right_rounded, color: solukYazi), onTap: onTap,
    ),
  );
}

class FavorilerSayfasi extends StatefulWidget {
  const FavorilerSayfasi({super.key});
  @override
  State<FavorilerSayfasi> createState() => _FavorilerSayfasiState();
}
class _FavorilerSayfasiState extends State<FavorilerSayfasi> {
  List<Map<String, dynamic>> liste = [];
  @override
  void initState() { super.initState(); yukle(); }
  Future<void> yukle() async { final x = await EkOzellikDeposu.favorileriOku(); if (mounted) setState(() => liste = x); }
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Favorilerim'), actions: [IconButton(onPressed: yukle, icon: const Icon(Icons.refresh))]),
    body: liste.isEmpty ? const _BosEkOzellik(metin: 'Henüz favorin yok. Bir içeriğin detayından favorilerine ekleyebilirsin.') : ListView.builder(
      padding: const EdgeInsets.all(14), itemCount: liste.length,
      itemBuilder: (context, i) { final e = liste[i]; return _EkIcerikSatiri(
        icerik: e, altMetin: e['_tur'] == 'tv' ? 'Dizi' : 'Film',
        trailing: IconButton(icon: const Icon(Icons.favorite, color: netflixKirmizi), onPressed: () async { await EkOzellikDeposu.favoriDegistir((e['_tur'] ?? 'movie').toString(), e); await yukle(); }),
      ); },
    ),
  );
}

class OzelListelerSayfasi extends StatefulWidget {
  const OzelListelerSayfasi({super.key});
  @override
  State<OzelListelerSayfasi> createState() => _OzelListelerSayfasiState();
}
class _OzelListelerSayfasiState extends State<OzelListelerSayfasi> {
  Map<String, List<Map<String, dynamic>>> listeler = {};
  @override
  void initState() { super.initState(); yukle(); }
  Future<void> yukle() async { final x = await EkOzellikDeposu.listeleriOku(); if (mounted) setState(() => listeler = x); }
  Future<void> olustur() async {
    final c = TextEditingController();
    final ad = await showDialog<String>(context: context, builder: (ctx) => AlertDialog(
      backgroundColor: kartAcik, title: const Text('Yeni liste'),
      content: TextField(controller: c, autofocus: true, decoration: const InputDecoration(hintText: 'Örn. Hafta sonu izle')),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Vazgeç')), FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: const Text('Oluştur'))],
    ));
    c.dispose(); if (ad == null || ad.trim().isEmpty) return;
    try { await EkOzellikDeposu.listeOlustur(ad); await yukle(); } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString()))); }
  }
  Future<void> icerikSec(String ad) async {
    final tumu = <Map<String, dynamic>>[];
    for (final k in filmKategorileri) { for (final e in await ArsivDeposu.kategoriOku('movie', k)) { tumu.add({...e, '_tur':'movie'}); } }
    for (final k in diziKategorileri) { for (final e in await ArsivDeposu.kategoriOku('tv', k)) { tumu.add({...e, '_tur':'tv'}); } }
    if (!mounted) return;
    final secilen = await showModalBottomSheet<Map<String, dynamic>>(context: context, backgroundColor: kartAcik, builder: (ctx) => SafeArea(child: SizedBox(height: MediaQuery.of(ctx).size.height*.7, child: ListView.builder(
      itemCount: tumu.length, itemBuilder: (ctx, i) { final e=tumu[i]; return ListTile(title: Text(icerikAdi(e)), subtitle: Text(e['_tur']=='tv'?'Dizi':'Film', style: const TextStyle(color:solukYazi)), onTap:()=>Navigator.pop(ctx,e)); },
    ))));
    if (secilen != null) { await EkOzellikDeposu.listeyeEkle(ad, (secilen['_tur'] ?? 'movie').toString(), secilen); await yukle(); }
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Özel listelerim')),
    floatingActionButton: FloatingActionButton.extended(onPressed: olustur, icon: const Icon(Icons.add), label: const Text('Liste oluştur')),
    body: listeler.isEmpty ? const _BosEkOzellik(metin: 'Henüz özel listen yok. + düğmesiyle ilk listeni oluştur.') : ListView(
      padding: const EdgeInsets.all(14), children: listeler.entries.map((entry) => Card(color:kartRengi, child: ExpansionTile(
        initiallyExpanded: false, title: Text(entry.key, style: const TextStyle(fontWeight:FontWeight.bold)), subtitle: Text('${entry.value.length} içerik', style: const TextStyle(color:solukYazi)),
        trailing: PopupMenuButton<String>(onSelected:(v) async { if(v=='ekle') await icerikSec(entry.key); if(v=='sil') { await EkOzellikDeposu.listeSil(entry.key); await yukle(); } }, itemBuilder:(ctx)=>const [PopupMenuItem(value:'ekle', child:Text('İçerik ekle')), PopupMenuItem(value:'sil', child:Text('Listeyi sil'))]),
        children: entry.value.map((e) => ListTile(title:Text(icerikAdi(e)), subtitle:Text(e['_tur']=='tv'?'Dizi':'Film', style:const TextStyle(color:solukYazi)), trailing:IconButton(icon:const Icon(Icons.remove_circle_outline), onPressed:() async { await EkOzellikDeposu.listedenCikar(entry.key, (e['_kimlik'] ?? '').toString()); await yukle(); }))).toList(),
      ))).toList(),
    ),
  );
}

class IzlemeGunluguSayfasi extends StatefulWidget {
  const IzlemeGunluguSayfasi({super.key});
  @override
  State<IzlemeGunluguSayfasi> createState() => _IzlemeGunluguSayfasiState();
}
class _IzlemeGunluguSayfasiState extends State<IzlemeGunluguSayfasi> {
  List<Map<String, dynamic>> gecmis = [];
  DateTime seciliAy = DateTime(DateTime.now().year, DateTime.now().month);
  @override
  void initState() { super.initState(); yukle(); }
  Future<void> yukle() async { final x=await EkOzellikDeposu.gecmisOku(); if(mounted) setState(()=>gecmis=x); }
  @override
  Widget build(BuildContext context) {
    final ayKayitlari = gecmis.where((e) { final d=DateTime.tryParse((e['tarih']??'').toString()); return d!=null && d.year==seciliAy.year && d.month==seciliAy.month; }).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('İzleme günlüğüm'), actions:[IconButton(onPressed:yukle, icon:const Icon(Icons.refresh))]),
      body: ListView(padding:const EdgeInsets.all(16), children:[
        Row(children:[IconButton(onPressed:()=>setState(()=>seciliAy=DateTime(seciliAy.year,seciliAy.month-1)), icon:const Icon(Icons.chevron_left)), Expanded(child:Text('${_ayAdi(seciliAy.month)} ${seciliAy.year}', textAlign:TextAlign.center, style:const TextStyle(fontWeight:FontWeight.bold,fontSize:18))), IconButton(onPressed:()=>setState(()=>seciliAy=DateTime(seciliAy.year,seciliAy.month+1)), icon:const Icon(Icons.chevron_right))]),
        const SizedBox(height:8),
        GridView.count(shrinkWrap:true, physics:const NeverScrollableScrollPhysics(), crossAxisCount:7, childAspectRatio:1.2, children:[for(final g in ['Pzt','Sal','Çar','Per','Cum','Cmt','Paz']) Center(child:Text(g,style:const TextStyle(color:solukYazi,fontSize:11))), ...List.generate(DateTime(seciliAy.year,seciliAy.month,1).weekday-1,(_)=>const SizedBox()), ...List.generate(DateTime(seciliAy.year,seciliAy.month+1,0).day,(i){ final gun=i+1; final varMi=ayKayitlari.any((e)=>DateTime.tryParse((e['tarih']??'').toString())?.day==gun); return Container(margin:const EdgeInsets.all(2), decoration:BoxDecoration(color:varMi?netflixKirmizi.withOpacity(.25):kartRengi,borderRadius:BorderRadius.circular(8),border:varMi?Border.all(color:netflixKirmizi):null), child:Center(child:Text('$gun',style:TextStyle(color:varMi?Colors.white:solukYazi,fontWeight:varMi?FontWeight.bold:FontWeight.normal)))); })]),
        const SizedBox(height:20),
        Text('BU AY • ${ayKayitlari.length} KAYIT',style:const TextStyle(color:altinVurgu,fontWeight:FontWeight.bold,fontSize:11,letterSpacing:1.2)),
        const SizedBox(height:8),
        if(ayKayitlari.isEmpty) const _BosEkOzellik(metin:'Bu ay için kayıt yok. İçerik detayından izleme tarihi ekleyebilirsin.') else ...ayKayitlari.map((e)=>_EkIcerikSatiri(icerik:{'ozelIsim':e['isim'],'poster':e['poster']}, altMetin:DateTime.tryParse((e['tarih']??'').toString())?.toString().split(' ').first ?? 'Tarih yok')),
        const SizedBox(height:22),
        const Text('SON İZLEME KAYITLARI',style:TextStyle(color:altinVurgu,fontWeight:FontWeight.bold,fontSize:11,letterSpacing:1.2)),
        const SizedBox(height:8),
        ...gecmis.take(30).map((e)=>_EkIcerikSatiri(icerik:{'ozelIsim':e['isim'],'poster':e['poster']},altMetin:'${e['tur']=='tv'?'Dizi':'Film'} • ${(e['tarih']??'').toString().split('T').first}')),
      ]),
    );
  }
  String _ayAdi(int m) => const ['','Ocak','Şubat','Mart','Nisan','Mayıs','Haziran','Temmuz','Ağustos','Eylül','Ekim','Kasım','Aralık'][m];
}

class _EkIcerikSatiri extends StatelessWidget {
  final Map<String,dynamic> icerik;
  final String altMetin;
  final Widget? trailing;
  const _EkIcerikSatiri({required this.icerik,required this.altMetin,this.trailing});
  @override
  Widget build(BuildContext context)=>Container(margin:const EdgeInsets.only(bottom:9),decoration:BoxDecoration(color:kartRengi,borderRadius:BorderRadius.circular(13)),child:ListTile(
    leading:ClipRRect(borderRadius:BorderRadius.circular(7),child:PosterGorseli(poster:icerik['poster']?.toString(),width:42,height:60)),
    title:Text(icerikAdi(icerik),maxLines:2,overflow:TextOverflow.ellipsis,style:const TextStyle(fontWeight:FontWeight.bold,fontSize:13)),
    subtitle:Text(altMetin,style:const TextStyle(color:solukYazi,fontSize:11)),trailing:trailing,
  ));
}

class _BosEkOzellik extends StatelessWidget {
  final String metin;
  const _BosEkOzellik({required this.metin});
  @override
  Widget build(BuildContext context)=>Center(child:Padding(padding:const EdgeInsets.all(30),child:Text(metin,textAlign:TextAlign.center,style:const TextStyle(color:solukYazi,height:1.5))));
}
