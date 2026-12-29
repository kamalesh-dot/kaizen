import 'dart:ui';
import 'package:flutter/material.dart';

/// The only five colours in the app.
abstract final class C {
  static const silver = Color(0xFFC9D0D6);
  static const slate = Color(0xFF6F7780);
  static const lime = Color(0xFFC7FF2E);
  static const black = Color(0xFF0A0A0A);
  static const ivory = Color(0xFFF7F7F1);
}

abstract final class T {
  static const s = 8.0, m = 16.0, l = 24.0, xl = 40.0;
  static const radius = 24.0;
  static const fast = Duration(milliseconds: 140);
  static const slow = Duration(milliseconds: 700);
  static const curve = Curves.easeOutCubic;
  static const spring = Curves.easeOutBack;

  static Duration motion(BuildContext c, Duration d) =>
      MediaQuery.of(c).disableAnimations ? Duration.zero : d;

  static TextStyle type(double size, int weight, Color color) => TextStyle(
        fontFamily: 'SpaceGrotesk',
        fontSize: size,
        height: size > 30 ? 1.05 : 1.35,
        letterSpacing: size > 30 ? -1.5 : 0,
        color: color,
        fontWeight: FontWeight.values[weight ~/ 100 - 1],
        fontVariations: [FontVariation('wght', weight.toDouble())],
        fontFeatures: const [FontFeature.tabularFigures()],
      );

  static ThemeData theme(Brightness b) {
    final dark = b == Brightness.dark;
    final bg = dark ? C.black : C.ivory;
    final fg = dark ? C.ivory : C.black;
    final card = dark ? C.slate : C.silver;
    return ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: bg,
      splashColor: C.lime.withAlpha(50),
      highlightColor: C.lime.withAlpha(30),
      colorScheme: ColorScheme(
        brightness: b,
        primary: C.lime,
        onPrimary: C.black,
        secondary: C.slate,
        onSecondary: C.ivory,
        error: fg,
        onError: bg,
        surface: bg,
        onSurface: fg,
        surfaceContainer: card,
        onSurfaceVariant: dark ? C.silver : C.slate,
        shadow: C.black,
        surfaceTint: card,
      ),
      textTheme: TextTheme(
        displayLarge: type(72, 700, fg),
        headlineMedium: type(34, 700, fg),
        titleMedium: type(18, 600, fg),
        bodyMedium: type(15, 400, fg),
        labelMedium: type(13, 500, fg),
      ),
    );
  }
}
