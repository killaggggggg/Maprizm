// ignore_for_file: avoid_print
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:google_fonts/google_fonts.dart';
import 'firebase_options.dart';
import 'screens/explorer_screen.dart';

final ValueNotifier<ThemeMode> themeNotifier = ValueNotifier(ThemeMode.dark);

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  } catch (e) {
    print("Firebase Error: $e");
  }
  runApp(const MaprizmApp());
}

class MaprizmApp extends StatelessWidget {
  const MaprizmApp({super.key});

  @override
  Widget build(BuildContext context) {
    // โหลดฟอนต์ Prompt มารอไว้เลย
    final fontFamily = GoogleFonts.prompt().fontFamily;

    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeNotifier,
      builder: (context, mode, child) {
        return MaterialApp(
          title: 'Maprizm',
          debugShowCheckedModeBanner: false,
          themeMode: mode,
          theme: ThemeData(
            useMaterial3: true,
            brightness: Brightness.light,
            colorSchemeSeed: const Color(0xFF2962FF),
            fontFamily: fontFamily, // ป้องกันบัค Interpolate TextStyles
            cardTheme: CardThemeData(
              elevation: 2, 
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))
            ),
          ),
          darkTheme: ThemeData(
            useMaterial3: true,
            brightness: Brightness.dark,
            colorSchemeSeed: const Color(0xFF00E676),
            scaffoldBackgroundColor: const Color(0xFF0A0A0A),
            fontFamily: fontFamily, // ป้องกันบัค Interpolate TextStyles
            cardTheme: CardThemeData(
              color: const Color(0xFF1A1A1A), 
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))
            ),
          ),
          home: const ExplorerScreen(),
        );
      },
    );
  }
}