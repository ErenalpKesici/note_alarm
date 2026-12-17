import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'home_page.dart';
import 'strings.dart';

void main() => runApp(const NoteAlarmApp());

class NoteAlarmApp extends StatelessWidget {
  const NoteAlarmApp({super.key});

  @override
  Widget build(BuildContext context) {
    const seed = Color(0xFF4C6FFF);
    return MaterialApp(
      onGenerateTitle: (context) => S.of(context).appName,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: seed),
      darkTheme: ThemeData(colorSchemeSeed: seed, brightness: Brightness.dark),
      // Follows the phone language, or the per-app language set from the app (Android 13+).
      supportedLocales: const [Locale('en'), Locale('tr')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: const HomePage(),
    );
  }
}
