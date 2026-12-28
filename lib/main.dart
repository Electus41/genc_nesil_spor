import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'core/constants.dart';
import 'core/notification_service.dart';
import 'screens/activities_screen.dart';
import 'screens/login_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (!SupabaseAyar.hazir) {
    runApp(const KurulumBekliyor());
    return;
  }

  await Supabase.initialize(
    url: SupabaseAyar.url,
    publishableKey: SupabaseAyar.anahtar,
  );

  await NotificationService.baslat();

  final prefs = await SharedPreferences.getInstance();
  final beniHatirla = prefs.getBool('beni_hatirla') ?? true;
  final mevcutOturum = Supabase.instance.client.auth.currentSession;

  bool dogrudanGiris = false;
  if (mevcutOturum != null) {
    if (beniHatirla) {
      dogrudanGiris = true;
      await NotificationService.kullaniciCihaziniSenkronizeEt();
    } else {
      await Supabase.instance.client.auth.signOut();
    }
  }

  runApp(GencNesilApp(dogrudanGiris: dogrudanGiris));
}

class GencNesilApp extends StatelessWidget {
  final bool dogrudanGiris;
  const GencNesilApp({super.key, required this.dogrudanGiris});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Genç Nesil Spor Kulübü',
      locale: const Locale('tr', 'TR'),
      supportedLocales: const [Locale('tr', 'TR'), Locale('en', 'US')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: kulupTemasi(),
      home: dogrudanGiris ? const ActivitiesScreen() : const LoginScreen(),
    );
  }
}

ThemeData kulupTemasi() => ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: AppColors.accent)
          .copyWith(primary: AppColors.accent, surface: AppColors.card),
      scaffoldBackgroundColor: AppColors.background,
    );

/// Veritabanı bilgileri girilmeden önce görünen ekran.
class KurulumBekliyor extends StatelessWidget {
  const KurulumBekliyor({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Genç Nesil Spor Kulübü',
      theme: kulupTemasi(),
      home: Scaffold(
        backgroundColor: AppColors.accent,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset('assets/images/logo_beyaz.png', width: 260),
              const SizedBox(height: 24),
              const Text('Uygulama hazırlanıyor',
                  style: TextStyle(color: Colors.white, fontSize: 16)),
            ],
          ),
        ),
      ),
    );
  }
}
