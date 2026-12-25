import 'package:flutter/material.dart';

import 'screens/home_screen.dart';
import 'services/preset_storage.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const PhotoFitApp());
}

class PhotoFitApp extends StatefulWidget {
  const PhotoFitApp({super.key});

  @override
  State<PhotoFitApp> createState() => _PhotoFitAppState();
}

class _PhotoFitAppState extends State<PhotoFitApp> {
  bool _isMalayalam = false;

  @override
  void initState() {
    super.initState();
    _loadLang();
  }

  Future<void> _loadLang() async {
    final saved = await PresetStorage.loadIsMalayalam();
    if (mounted) setState(() => _isMalayalam = saved);
  }

  Future<void> _toggleLanguage() async {
    final next = !_isMalayalam;
    setState(() => _isMalayalam = next);
    await PresetStorage.saveIsMalayalam(next);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF0F766E),
      brightness: Brightness.light,
    );
    return MaterialApp(
      title: 'Exam Photos Resizer',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: scheme,
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF4F7F6),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFFF4F7F6),
          surfaceTintColor: Colors.transparent,
          elevation: 0,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFFFAFBFB),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
      home: HomeScreen(
        isMalayalam: _isMalayalam,
        onToggleLanguage: _toggleLanguage,
      ),
    );
  }
}
