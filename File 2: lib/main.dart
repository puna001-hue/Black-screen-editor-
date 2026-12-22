import 'package:flutter/material.dart';
import 'screens/editor_screen.dart';

void main() => runApp(const BlackScreenEditorApp());

class BlackScreenEditorApp extends StatelessWidget {
  const BlackScreenEditorApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Black Screen Editor',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: Colors.black,
        colorScheme: const ColorScheme.dark(
          primary: Colors.white,
          surface: Color(0xFF111111),
        ),
        useMaterial3: true,
      ),
      home: const EditorScreen(),
    );
  }
}