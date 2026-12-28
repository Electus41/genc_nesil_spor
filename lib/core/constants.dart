import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final supabase = Supabase.instance.client;

class AppColors {
  static const Color background = Color(0xFFF8F5F6);
  static const Color secondary = Color(0xFFF8F5F6);
  static const Color card = Color(0xFFFFFFFF);
  static const Color inputFill = Color(0xFFF2EBED);
  static const Color accent = Color(0xFF88122D);
  static const Color accentKoyu = Color(0xFF5E0A1E);

  static const Color yazi = Color(0xFF1F1A1B);
  static const Color yazi70 = Color(0xC71F1A1B);
  static const Color yazi60 = Color(0xB31F1A1B);
  static const Color yazi54 = Color(0xA61F1A1B);
  static const Color yazi38 = Color(0x801F1A1B);
  static const Color yazi30 = Color(0x591F1A1B);
  static const Color yazi24 = Color(0x3D1F1A1B);
  static const Color yazi12 = Color(0x1F1F1A1B);
  static const Color yazi10 = Color(0x1A1F1A1B);

  static const Color yesil = Color(0xFF2E7D32);
  static const Color mavi = Color(0xFF1565C0);
  static const Color turuncu = Color(0xFFB26A00);
  static const Color amber = Color(0xFF8D6200);
  static const Color mor = Color(0xFF6A1B9A);
}

/// Kulübe ait Supabase projesinin adresi ve herkese açık (publishable) anahtarı.
/// Gizli (service_role) anahtar buraya YAZILMAZ.
class SupabaseAyar {
  static const String url = 'https://nbsrtvgzmtaggbjmfbnf.supabase.co';
  static const String anahtar = 'sb_publishable_OJRjyIS0YJTonGy3Z4FOIQ_tffg40Dh';
  static bool get hazir => url.isNotEmpty && anahtar.isNotEmpty;
}

class OneSignalConfig {
  /// Kulübe ait OneSignal uygulama kimliği. Boşken bildirim kapalıdır.
  static const String appId = '';
}
