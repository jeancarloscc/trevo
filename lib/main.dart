import 'package:flutter/material.dart';

import 'config/app_theme.dart';
import 'screens/home_screen.dart';

void main() {
  runApp(const TrevoApp());
}

/// Aplicativo de consulta de resultados das loterias brasileiras.
class TrevoApp extends StatelessWidget {
  const TrevoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Trevo · Loterias',
      debugShowCheckedModeBanner: false,
      theme: lightTheme,
      darkTheme: darkTheme,
      home: const HomeScreen(),
    );
  }
}
