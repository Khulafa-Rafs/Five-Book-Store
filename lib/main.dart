import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'screens/splash_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(const FiveBookStoreApp());
}

class FiveBookStoreApp extends StatelessWidget {
  const FiveBookStoreApp({super.key});

  @override
  Widget build(BuildContext context) {
    const primaryNavy = Color(0xFF1A237E);
    const accentTeal = Color(0xFF00897B);

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Five Book Store',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: primaryNavy,
          primary: primaryNavy,
          secondary: accentTeal,
          surface: const Color(0xFFF1F4FB),
        ),
        scaffoldBackgroundColor: const Color(0xFFF1F4FB),
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 2,
          shadowColor: primaryNavy.withValues(alpha: 0.12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: Colors.indigo.shade100),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: Colors.indigo.shade100),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: primaryNavy, width: 1.8),
          ),
        ),
      ),
      home: const SplashScreen(),
    );
  }
}
