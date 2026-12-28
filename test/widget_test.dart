import 'package:flutter_test/flutter_test.dart';
import 'package:genc_nesil_spor/core/ortak.dart';
import 'package:genc_nesil_spor/screens/brans_screen.dart';

void main() {
  test('tarih yazımları çözülür', () {
    expect(tarihCoz('5 Mart 2026')!.start, DateTime(2026, 3, 5));
    expect(tarihCoz('5.3.2026')!.start, DateTime(2026, 3, 5));
    final aralik = tarihCoz('5 Mart 2026 - 8 Mart 2026')!;
    expect(aralik.end, DateTime(2026, 3, 8));
    expect(tarihCoz('belirsiz'), isNull);
  });

  test('tarih ve para gösterimi', () {
    expect(tarihGoster('5 Mart 2026 - 8 Mart 2026'), '5 - 8 Mart 2026');
    expect(para(1234567.5), '1.234.567,50 ₺');
  });

  test('yetki kuralları', () {
    const uye = Yetki(
        id: '1',
        adSoyad: '',
        unvan: '',
        birim: '',
        rol: uyeRolu,
        onay: 'onaylandı',
        ilceYoneticisi: false);
    expect(uye.yazabilir, isFalse);
    expect(uye.egitmen, isFalse);
    expect(uye.yonetebilir({'sorumlu_birim_id': '9'}), isFalse);
    expect(uye.durumDegistirebilir({'atanan_kisi_id': '1'}), isTrue);
  });

  test('hafta pazartesiden başlar', () {
    expect(haftaBasi(DateTime(2026, 12, 28)), DateTime(2026, 12, 28));
    expect(haftaBasi(DateTime(2027, 1, 3, 15)), DateTime(2026, 12, 28));
  });
}
