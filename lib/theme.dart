import 'package:daytim/widgets/motion2.dart';
import 'package:daytim/widgets/motion.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class DT {
  static const accent = Color(0xFFE8501F);
  static const teal = Color(0xFF14796E);
  static const amber = Color(0xFFDB7A06);
  static const violet = Color(0xFF7C3AED);
  static const eventColors = [accent, teal, amber, violet];
}

class Palette {
  final Color bg, card, border, text, muted;
  const Palette(this.bg, this.card, this.border, this.text, this.muted);
  static const dark = Palette(Color(0xFF271F1A), Color(0xFF141414), Color(0xFF3A3530), Color(0xFFFAF5EF), Color(0xFF9C948C));
  static const light = Palette(Color(0xFFFAF5EF), Color(0xFFFFFFFF), Color(0xFFE6DDD3), Color(0xFF1E1813), Color(0xFF7A7068));
  static Palette of(BuildContext c) => Theme.of(c).brightness == Brightness.dark ? dark : light;
}

ThemeData buildTheme(bool dark) {
  final p = dark ? Palette.dark : Palette.light;
  final base = ThemeData(
      pageTransitionsTheme: dtZoomPageTransitions,
    brightness: dark ? Brightness.dark : Brightness.light,
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(seedColor: DT.accent, brightness: dark ? Brightness.dark : Brightness.light, primary: DT.accent),
    scaffoldBackgroundColor: p.bg,
  );
  final text = GoogleFonts.robotoTextTheme(base.textTheme).apply(bodyColor: p.text, displayColor: p.text);
  return base.copyWith(
    textTheme: text,
    appBarTheme: AppBarTheme(backgroundColor: p.bg, elevation: 0, foregroundColor: p.text),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: dark ? const Color(0xFF2A221C) : const Color(0xFFF1E9DF),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: p.border)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: p.border)),
    ),
  );
}

TextStyle serif(BuildContext c, {double size = 24, FontWeight w = FontWeight.w700}) =>
    GoogleFonts.notoSerif(fontSize: size, fontWeight: w, color: Palette.of(c).text);
