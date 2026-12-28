import 'package:flutter/material.dart';
import '../core/constants.dart';
import '../core/notification_service.dart';
import '../core/ortak.dart';

class PendingApprovalsScreen extends StatefulWidget {
  const PendingApprovalsScreen({super.key});

  @override
  State<PendingApprovalsScreen> createState() => _PendingApprovalsScreenState();
}

class _PendingApprovalsScreenState extends State<PendingApprovalsScreen> {
  late Stream<List<Map<String, dynamic>>> _stream;
  Yetki? _yetki;
  bool _yukleniyor = true;

  @override
  void initState() {
    super.initState();
    _stream = supabase
        .from('faaliyetler')
        .stream(primaryKey: ['id'])
        .eq('onay_durumu', 'Bekliyor')
        .order('created_at');

    Yetki.yukle().then((y) {
      if (mounted) {
        setState(() {
          _yetki = y;
          _yukleniyor = false;
        });
      }
    });
  }

  Future<void> _islemYap(Map<String, dynamic> f, bool onay) async {
    if (!onay) {
      final eminMi = await onayDialogu(context,
          baslik: 'Faaliyeti Reddet',
          mesaj: 'Bu faaliyet tamamen silinecek. Onaylıyor musunuz?');
      if (!eminMi) return;
    }
    try {
      final tablo = supabase.from('faaliyetler');
      final sonuc = onay
          ? await tablo
              .update({'onay_durumu': 'Onaylandı'})
              .eq('id', f['id'])
              .select('id')
          : await tablo.delete().eq('id', f['id']).select('id');
      if (!mounted) return;
      if (sonuc.isEmpty) {
        bildir(context, 'Bu işlem için yetkiniz yok.', renk: Colors.orange);
        return;
      }
      if (!onay) {
        bildir(context, 'Faaliyet reddedildi ve silindi.', renk: Colors.red);
        return;
      }
      String? hata;
      if (f['atanan_kisi_id'] != null) {
        hata = await NotificationService.gorevBildirimiGonder(
          hedefKullaniciId: f['atanan_kisi_id'].toString(),
          faaliyetBaslik: f['baslik'].toString(),
          tarih: f['tarih'].toString(),
          birim: (f['hedef_birim'] ?? 'Genel').toString(),
          baslik: '✅ Göreviniz Onaylandı!',
        );
      }
      if (!mounted) return;
      hata == null
          ? bildir(context, 'Faaliyet onaylandı ve yayına alındı.')
          : bildir(context, 'Onaylandı, ancak bildirim gönderilemedi.',
              renk: Colors.orange);
    } catch (e) {
      debugPrint('Onay işlemi yapılamadı: $e');
      if (mounted) {
        bildir(context, 'İşlem yapılamadı. Lütfen tekrar deneyin.',
            renk: Colors.red);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_yukleniyor) {
      return const Scaffold(
        backgroundColor: AppColors.background,
        body: Center(child: CircularProgressIndicator(color: AppColors.accent)),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Onay Bekleyen Faaliyetler',
            style: TextStyle(color: Colors.white, fontSize: 16)),
        backgroundColor: AppColors.accent,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: StreamBuilder<List<Map<String, dynamic>>>(
        stream: _stream,
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(
                child: CircularProgressIndicator(color: AppColors.accent));
          }

          final liste = snapshot.data!.where((f) {
            if (_yetki?.admin ?? false) return true;
            return f['ilce_id']?.toString() == _yetki?.ilceId;
          }).toList();

          if (liste.isEmpty) {
            return const Center(
                child: Text('Onay bekleyen faaliyet yok.',
                    style: TextStyle(color: AppColors.yazi54)));
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: liste.length,
            itemBuilder: (context, i) {
              final f = liste[i];
              return Card(
                color: AppColors.card,
                margin: const EdgeInsets.only(bottom: 12),
                child: ListTile(
                  title: Text(f['baslik']?.toString() ?? '',
                      style: const TextStyle(
                          color: AppColors.yazi, fontWeight: FontWeight.bold)),
                  subtitle: Text(
                      'Ekleyen: ${f['olusturan_unvan']} • Tarih: ${f['tarih']} ',
                      style:
                          const TextStyle(color: AppColors.yazi70, fontSize: 12)),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                          icon:
                              const Icon(Icons.close, color: Colors.redAccent),
                          onPressed: () => _islemYap(f, false)),
                      IconButton(
                          icon: const Icon(Icons.check,
                              color: AppColors.yesil),
                          onPressed: () => _islemYap(f, true)),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
