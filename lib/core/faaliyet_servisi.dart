import 'package:flutter/material.dart';
import 'constants.dart';
import 'notification_service.dart';
import 'ortak.dart';

class FaaliyetServisi {
  static const _yetkiYok = 'Bu kaydı değiştirme yetkiniz yok.';

  static Future<bool> kaydet(BuildContext context,
      {Map<String, dynamic>? mevcut,
      required Map<String, dynamic> veri}) async {
    try {
      if (mevcut == null) {
        await supabase.from('faaliyetler').insert(veri);
      } else {
        // Yetki kuralı engellerse hata dönmez, hiçbir satır değişmez.
        final sonuc = await supabase
            .from('faaliyetler')
            .update(veri)
            .eq('id', mevcut['id'])
            .select('id');
        if (sonuc.isEmpty) {
          if (context.mounted) bildir(context, _yetkiYok, renk: Colors.orange);
          return false;
        }
      }
    } catch (e) {
      debugPrint('Kaydetme hatası: $e');
      if (context.mounted) {
        bildir(context, 'Kaydedilemedi. Bağlantınızı ve yetkinizi kontrol edin.',
            renk: Colors.red);
      }
      return false;
    }

    // Bildirim hatası kaydı geri almaz, yalnızca kullanıcıya söylenir.
    final kisi = veri['atanan_kisi_id'];
    if (kisi != null &&
        veri['onay_durumu'] != 'Bekliyor' &&
        (mevcut == null || mevcut['atanan_kisi_id'] != kisi)) {
      final hata = await NotificationService.gorevBildirimiGonder(
        hedefKullaniciId: kisi.toString(),
        faaliyetBaslik: veri['baslik'].toString(),
        tarih: veri['tarih'].toString(),
        birim: (veri['hedef_birim'] ?? 'Genel').toString(),
        baslik: mevcut == null
            ? '📢 Yeni Bir Görev Atandı!'
            : '🔄 Görev Size Devredildi / Onaylandı',
      );
      if (hata != null && context.mounted) {
        bildir(context, 'Kaydedildi, ancak bildirim gönderilemedi.',
            renk: Colors.orange);
      }
    }
    return true;
  }

  static Future<bool> sil(BuildContext context, Map<String, dynamic> f) async {
    final onay = await onayDialogu(context,
        baslik: 'Faaliyeti Sil',
        mesaj: '"${f['baslik']}" silinecek. Onaylıyor musunuz?');
    if (!onay) return false;
    try {
      final sonuc = await supabase
          .from('faaliyetler')
          .delete()
          .eq('id', f['id'])
          .select('id');
      if (context.mounted) {
        sonuc.isEmpty
            ? bildir(context, 'Silme yetkiniz yok.', renk: Colors.orange)
            : bildir(context, 'Faaliyet başarıyla silindi.');
      }
      return sonuc.isNotEmpty;
    } catch (e) {
      debugPrint('Faaliyet silinemedi: $e');
      if (context.mounted) bildir(context, 'Silinemedi.', renk: Colors.red);
      return false;
    }
  }

  static Future<void> durumGuncelle(
      BuildContext context, Map<String, dynamic> f, String yeniDurum) async {
    try {
      final sonuc = await supabase
          .from('faaliyetler')
          .update({'durum': yeniDurum})
          .eq('id', f['id'])
          .select('id');
      if (context.mounted) {
        sonuc.isEmpty
            ? bildir(context, _yetkiYok, renk: Colors.orange)
            : bildir(context, 'Durum başarıyla güncellendi.');
      }
    } catch (e) {
      debugPrint('Durum güncellenemedi: $e');
      if (context.mounted) bildir(context, 'Güncellenemedi.', renk: Colors.red);
    }
  }
}
