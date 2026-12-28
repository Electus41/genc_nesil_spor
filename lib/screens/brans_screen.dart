import 'package:flutter/material.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../core/constants.dart';
import '../core/ortak.dart';

enum Brans {
  okculuk('Okçuluk', 'Sporcu', 'Kurs Grubu', 'Ders',
      ['Başlangıç', 'Gelişim', 'Yarışma']),
  izcilik('İzcilik', 'İzci', 'Oba', 'Faaliyet',
      ['Yavrukurt', 'İzci', 'Ergin', 'Lider']);

  const Brans(this.ad, this.kisi, this.grup, this.oturum, this.seviyeler);
  final String ad, kisi, grup, oturum;
  final List<String> seviyeler;
}

String _gunYaz(dynamic iso) {
  final d = DateTime.tryParse('${iso ?? ''}');
  return d == null ? '-' : tarihYaz(d);
}

String _adSoyad(Map<String, dynamic> o) => '${o['ad']} ${o['soyad']}'.trim();

/// Haftanın pazartesi günü.
DateTime haftaBasi(DateTime d) =>
    DateTime(d.year, d.month, d.day - (d.weekday - 1));

class BransScreen extends StatefulWidget {
  final Brans brans;
  const BransScreen({super.key, required this.brans});

  @override
  State<BransScreen> createState() => _BransScreenState();
}

class _BransScreenState extends State<BransScreen> {
  List<Map<String, dynamic>> _ogrenciler = [];
  List<Map<String, dynamic>> _dersler = [];
  DateTime _hafta = haftaBasi(DateTime.now());
  String _ara = '';
  bool _yukleniyor = true;

  Brans get b => widget.brans;

  @override
  void initState() {
    super.initState();
    _yukle();
  }

  Future<void> _yukle() async {
    try {
      final o = await supabase
          .from('ogrenciler')
          .select()
          .eq('brans', b.name)
          .order('ad');
      final d = await supabase
          .from('dersler')
          .select('*, yoklama(ogrenci_id, geldi)')
          .eq('brans', b.name)
          .order('tarih', ascending: false);
      if (!mounted) return;
      setState(() {
        _ogrenciler = List<Map<String, dynamic>>.from(o);
        _dersler = List<Map<String, dynamic>>.from(d);
        _yukleniyor = false;
      });
    } catch (e) {
      debugPrint('${b.ad} verileri alınamadı: $e');
      if (!mounted) return;
      setState(() => _yukleniyor = false);
      bildir(context, 'Veriler alınamadı.', renk: Colors.red);
    }
  }

  Future<bool> _yaz(Future<void> Function() islem) async {
    try {
      await islem();
      await _yukle();
      return true;
    } catch (e) {
      debugPrint('Kaydedilemedi: $e');
      if (mounted) {
        bildir(context, 'Kaydedilemedi. Yetkiniz olmayabilir.',
            renk: Colors.red);
      }
      return false;
    }
  }

  Future<void> _ogrenciFormu([Map<String, dynamic>? o]) async {
    final alan = {
      for (final k in ['ad', 'soyad', 'veli_ad', 'veli_telefon', 'grup', 'notlar'])
        k: TextEditingController(text: o?[k]?.toString() ?? '')
    };
    DateTime? dogum = DateTime.tryParse('${o?['dogum_tarihi'] ?? ''}');
    String seviye = b.seviyeler.contains(o?['seviye'])
        ? o!['seviye'] as String
        : b.seviyeler.first;
    bool aktif = o?['aktif'] != false;

    Widget kutu(String k, String etiket, IconData ikon, {TextInputType? tur}) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: TextField(
              controller: alan[k],
              keyboardType: tur,
              decoration: koyuInput(label: etiket, icon: ikon)),
        );

    final kaydet = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setM) => AlertDialog(
          title: Text(o == null ? 'Yeni ${b.kisi}' : '${b.kisi} Bilgileri'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              kutu('ad', 'Ad', Icons.person),
              kutu('soyad', 'Soyad', Icons.person_outline),
              OutlinedButton.icon(
                icon: const Icon(Icons.cake),
                label: Text(dogum == null
                    ? 'Doğum tarihi seç'
                    : tarihYaz(dogum!)),
                onPressed: () async {
                  final d = await showDatePicker(
                      context: ctx,
                      firstDate: DateTime(1950),
                      lastDate: DateTime.now(),
                      initialDate: dogum ?? DateTime(2015));
                  if (d != null) setM(() => dogum = d);
                },
              ),
              const SizedBox(height: 10),
              kutu('veli_ad', 'Veli Adı', Icons.family_restroom),
              kutu('veli_telefon', 'Veli Telefonu', Icons.phone,
                  tur: TextInputType.phone),
              kutu('grup', b.grup, Icons.groups),
              DropdownButtonFormField<String>(
                initialValue: seviye,
                decoration: koyuInput(label: 'Seviye', icon: Icons.military_tech),
                items: b.seviyeler
                    .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                    .toList(),
                onChanged: (v) => seviye = v ?? seviye,
              ),
              const SizedBox(height: 10),
              kutu('notlar', 'Notlar (ekipman, aidat vb.)', Icons.notes),
              SwitchListTile(
                title: const Text('Kaydı aktif'),
                value: aktif,
                onChanged: (v) => setM(() => aktif = v),
              ),
            ]),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('İptal')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Kaydet')),
          ],
        ),
      ),
    );
    if (kaydet != true) return;
    if (alan['ad']!.text.trim().isEmpty) {
      if (mounted) bildir(context, 'Ad boş olamaz.', renk: Colors.orange);
      return;
    }
    final veri = <String, dynamic>{
      for (final e in alan.entries) e.key: e.value.text.trim(),
      'brans': b.name,
      'seviye': seviye,
      'aktif': aktif,
      'dogum_tarihi': dogum == null ? null : isoTarih(dogum!),
    };
    await _yaz(() async {
      if (o == null) {
        await supabase.from('ogrenciler').insert(veri);
      } else {
        await supabase
            .from('ogrenciler')
            .update(veri)
            .eq('id', o['id'])
            .select('id')
            .single();
      }
    });
  }

  Future<void> _dersFormu() async {
    final konu = TextEditingController();
    final grup = TextEditingController();
    final egitmen = TextEditingController();
    DateTime tarih = DateTime.now();
    final kaydet = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setM) => AlertDialog(
          title: Text('Yeni ${b.oturum}'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              OutlinedButton.icon(
                icon: const Icon(Icons.event),
                label: Text(tarihYaz(tarih)),
                onPressed: () async {
                  final d = await showDatePicker(
                      context: ctx,
                      firstDate: DateTime(tarih.year - 1),
                      lastDate: DateTime(tarih.year + 2),
                      initialDate: tarih);
                  if (d != null) setM(() => tarih = d);
                },
              ),
              const SizedBox(height: 10),
              TextField(
                  controller: konu,
                  maxLines: 3,
                  decoration:
                      koyuInput(label: 'Yapılan / işlenen', icon: Icons.book)),
              const SizedBox(height: 10),
              TextField(
                  controller: grup,
                  decoration: koyuInput(
                      label: '${b.grup} (boşsa herkes)', icon: Icons.groups)),
              const SizedBox(height: 10),
              TextField(
                  controller: egitmen,
                  decoration: koyuInput(label: 'Eğitmen', icon: Icons.person)),
            ]),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('İptal')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Kaydet')),
          ],
        ),
      ),
    );
    if (kaydet != true || konu.text.trim().isEmpty) return;
    await _yaz(() => supabase.from('dersler').insert({
          'brans': b.name,
          'tarih': isoTarih(tarih),
          'konu': konu.text.trim(),
          'grup': grup.text.trim(),
          'egitmen': egitmen.text.trim(),
        }));
  }

  Future<void> _yoklamaAl(Map<String, dynamic> ders) async {
    final grup = (ders['grup'] ?? '').toString().toLowerCase();
    final kayitli = {
      for (final y in (ders['yoklama'] as List? ?? []))
        y['ogrenci_id'].toString(): y['geldi'] == true
    };
    final liste = _ogrenciler
        .where((o) =>
            kayitli.containsKey(o['id'].toString()) ||
            (o['aktif'] != false &&
                (grup.isEmpty ||
                    (o['grup'] ?? '').toString().toLowerCase() == grup)))
        .toList();
    final gelen = {
      for (final e in kayitli.entries)
        if (e.value) e.key
    };
    final kaydet = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setM) => AlertDialog(
          title: Text('Yoklama • ${_gunYaz(ders['tarih'])}'),
          content: SizedBox(
            width: 420,
            child: liste.isEmpty
                ? Text('Bu gruba kayıtlı ${b.kisi.toLowerCase()} yok.')
                : ListView(
                    shrinkWrap: true,
                    children: liste.map((o) {
                      final id = o['id'].toString();
                      return CheckboxListTile(
                        title: Text(_adSoyad(o)),
                        value: gelen.contains(id),
                        onChanged: (v) => setM(() =>
                            v == true ? gelen.add(id) : gelen.remove(id)),
                      );
                    }).toList(),
                  ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('İptal')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Kaydet')),
          ],
        ),
      ),
    );
    if (kaydet != true || liste.isEmpty) return;
    await _yaz(() => supabase.from('yoklama').upsert([
          for (final o in liste)
            {
              'ders_id': ders['id'],
              'ogrenci_id': o['id'],
              'geldi': gelen.contains(o['id'].toString()),
            }
        ], onConflict: 'ders_id,ogrenci_id'));
  }

  Future<void> _dersSil(Map<String, dynamic> d) async {
    final onay = await onayDialogu(context,
        baslik: '${b.oturum} silinsin mi?',
        mesaj: 'Yoklaması da silinir.');
    if (!onay) return;
    await _yaz(() =>
        supabase.from('dersler').delete().eq('id', d['id']).select().single());
  }

  List<Map<String, dynamic>> get _haftaDersleri {
    final son = DateTime(_hafta.year, _hafta.month, _hafta.day + 7);
    return _dersler.where((d) {
      final t = DateTime.tryParse('${d['tarih']}');
      return t != null && !t.isBefore(_hafta) && t.isBefore(son);
    }).toList();
  }

  /// (öğrenci, geldiği ders sayısı, yoklaması alınan ders sayısı)
  List<(Map<String, dynamic>, int, int)> get _haftaKatilim {
    final sonuc = <(Map<String, dynamic>, int, int)>[];
    for (final o in _ogrenciler) {
      var geldi = 0, toplam = 0;
      for (final d in _haftaDersleri) {
        for (final y in (d['yoklama'] as List? ?? [])) {
          if (y['ogrenci_id'] == o['id']) {
            toplam++;
            if (y['geldi'] == true) geldi++;
          }
        }
      }
      if (toplam > 0) sonuc.add((o, geldi, toplam));
    }
    return sonuc;
  }

  String get _haftaAdi =>
      '${tarihYaz(_hafta)} - ${tarihYaz(DateTime(_hafta.year, _hafta.month, _hafta.day + 6))}';

  Future<void> _haftaPdf() async {
    final pdf = pw.Document();
    final font = await PdfGoogleFonts.robotoRegular();
    final kalin = await PdfGoogleFonts.robotoBold();
    pdf.addPage(pw.MultiPage(
      theme: pw.ThemeData.withFont(base: font, bold: kalin),
      build: (_) => [
        pw.Text('GENÇ NESİL SPOR KULÜBÜ',
            style: pw.TextStyle(font: kalin, fontSize: 18)),
        pw.Text('${b.ad} Haftalık Raporu • $_haftaAdi'),
        pw.SizedBox(height: 12),
        for (final d in _haftaDersleri)
          pw.Text('• ${_gunYaz(d['tarih'])}: ${d['konu']}'),
        pw.SizedBox(height: 12),
        pw.TableHelper.fromTextArray(
          headers: [b.kisi, b.grup, 'Katılım'],
          data: [
            for (final (o, g, t) in _haftaKatilim)
              [_adSoyad(o), o['grup'] ?? '', '$g / $t']
          ],
        ),
      ],
    ));
    await Printing.sharePdf(
        bytes: await pdf.save(), filename: 'Genc_Nesil_${b.name}_hafta.pdf');
  }

  Widget _bos(String metin) => Center(
      child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(metin,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.yazi54))));

  Widget _kisiler() {
    final liste = _ogrenciler
        .where((o) => '${_adSoyad(o)} ${o['grup'] ?? ''}'
            .toLowerCase()
            .contains(_ara.toLowerCase()))
        .toList();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        FilledButton.icon(
            onPressed: _ogrenciFormu,
            icon: const Icon(Icons.person_add),
            label: Text('Yeni ${b.kisi} Kaydı')),
        const SizedBox(height: 12),
        TextField(
            onChanged: (v) => setState(() => _ara = v),
            decoration: koyuInput(
                label: 'Ara (ad veya ${b.grup.toLowerCase()})',
                icon: Icons.search)),
        const SizedBox(height: 8),
        Text(
            'Aktif: ${_ogrenciler.where((o) => o['aktif'] != false).length}  •  Toplam: ${_ogrenciler.length}'),
        for (final o in liste)
          Card(
            child: ListTile(
              title: Text(_adSoyad(o)),
              subtitle: Text([
                o['seviye'],
                o['grup'],
                o['veli_telefon'],
                if (o['aktif'] == false) 'Pasif'
              ].where((x) => x != null && '$x'.isNotEmpty).join(' • ')),
              onTap: () => _ogrenciFormu(o),
            ),
          ),
        if (liste.isEmpty) _bos('Henüz kayıt yok.'),
      ],
    );
  }

  Widget _oturumlar() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        FilledButton.icon(
            onPressed: _dersFormu,
            icon: const Icon(Icons.add),
            label: Text('Yeni ${b.oturum} Ekle')),
        const SizedBox(height: 8),
        for (final d in _dersler)
          Card(
            child: ListTile(
              title: Text('${d['konu']}'),
              subtitle: Text([
                _gunYaz(d['tarih']),
                d['grup'],
                d['egitmen'],
                'Katılan: ${(d['yoklama'] as List? ?? []).where((y) => y['geldi'] == true).length}'
              ].where((x) => x != null && '$x'.isNotEmpty).join(' • ')),
              trailing: IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => _dersSil(d)),
              onTap: () => _yoklamaAl(d),
            ),
          ),
        if (_dersler.isEmpty) _bos('Henüz ${b.oturum.toLowerCase()} yok.'),
      ],
    );
  }

  Widget _haftalik() {
    final katilim = _haftaKatilim;
    void kaydir(int gun) => setState(() =>
        _hafta = DateTime(_hafta.year, _hafta.month, _hafta.day + gun));
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(children: [
          IconButton(
              onPressed: () => kaydir(-7),
              icon: const Icon(Icons.chevron_left)),
          Expanded(child: Text(_haftaAdi, textAlign: TextAlign.center)),
          IconButton(
              onPressed: () => kaydir(7),
              icon: const Icon(Icons.chevron_right)),
        ]),
        Text('Yapılan ${b.oturum.toLowerCase()} sayısı: ${_haftaDersleri.length}'),
        for (final d in _haftaDersleri)
          Text('• ${_gunYaz(d['tarih'])}: ${d['konu']}'),
        const SizedBox(height: 12),
        for (final (o, g, t) in katilim)
          ListTile(
            dense: true,
            title: Text(_adSoyad(o)),
            trailing: Text('$g / $t'),
          ),
        if (katilim.isEmpty) _bos('Bu hafta yoklama alınmadı.'),
        if (_haftaDersleri.isNotEmpty)
          OutlinedButton.icon(
              onPressed: _haftaPdf,
              icon: const Icon(Icons.picture_as_pdf),
              label: const Text('Haftalık PDF')),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: AppColors.accent,
          foregroundColor: Colors.white,
          title: Text(b.ad),
          bottom: TabBar(
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: Colors.white,
            tabs: [
              Tab(text: b == Brans.okculuk ? 'Sporcular' : 'İzciler'),
              Tab(text: b == Brans.okculuk ? 'Dersler' : 'Faaliyetler'),
              const Tab(text: 'Haftalık'),
            ],
          ),
        ),
        body: _yukleniyor
            ? const Center(child: CircularProgressIndicator())
            : TabBarView(children: [_kisiler(), _oturumlar(), _haftalik()]),
      ),
    );
  }
}
