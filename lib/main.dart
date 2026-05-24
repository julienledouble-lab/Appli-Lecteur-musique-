import 'package:flutter/material.dart';
import 'screens/home_screen.dart';

void main() {
  runApp(const JuniusMusicApp());
}

class JuniusMusicApp extends StatelessWidget {
  const JuniusMusicApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Junius Music',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF8B5CF6),
          surface: Color(0xFF1A1A2E),
        ),
        scaffoldBackgroundColor: const Color(0xFF0F0F1A),
        useMaterial3: true,
      ),
      home: const HomeScreen(),
    );
  }
}
