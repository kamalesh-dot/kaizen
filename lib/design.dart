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
    final round = RoundedRectangleBorder(borderRadius: BorderRadius.circular(16));
    final lime = WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? C.lime : null);
    final onLime = WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? C.black : fg);
    return ThemeData(
      fontFamily: 'SpaceGrotesk',
      pageTransitionsTheme: const PageTransitionsTheme(builders: {TargetPlatform.android: DepthTransition()}),
      appBarTheme: AppBarTheme(backgroundColor: bg, foregroundColor: fg, elevation: 0, scrolledUnderElevation: 0),
      filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(backgroundColor: C.lime, foregroundColor: C.black, shape: round, elevation: 4, minimumSize: const Size(96, 48))),
      textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: fg, shape: round)),
      floatingActionButtonTheme: FloatingActionButtonThemeData(backgroundColor: C.lime, foregroundColor: C.black, elevation: 10, shape: round),
      inputDecorationTheme: InputDecorationTheme(
        floatingLabelStyle: TextStyle(color: fg),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: C.slate)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: fg, width: 2)),
        contentPadding: const EdgeInsets.all(T.m),
      ),
      textSelectionTheme: TextSelectionThemeData(cursorColor: fg),
      checkboxTheme: CheckboxThemeData(fillColor: lime, checkColor: const WidgetStatePropertyAll(C.black), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6))),
      segmentedButtonTheme: SegmentedButtonThemeData(style: ButtonStyle(backgroundColor: lime, foregroundColor: onLime)),
      chipTheme: ChipThemeData(selectedColor: C.lime, checkmarkColor: C.black, secondaryLabelStyle: const TextStyle(color: C.black), shape: round),
      dialogTheme: DialogThemeData(backgroundColor: bg, elevation: 16, shadowColor: C.black, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(T.radius))),
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: C.lime, linearTrackColor: C.slate),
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

LinearGradient cardGradient(BuildContext context) {
  final base = Theme.of(context).colorScheme.surfaceContainer;
  final light = Theme.of(context).brightness == Brightness.light;
  return LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color.lerp(base, light ? C.ivory : C.black, 0.45)!, base],
  );
}

/// Card entrance: tips up from depth once.
class Rise extends StatelessWidget {
  const Rise({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: T.motion(context, T.slow),
        curve: T.curve,
        child: child,
        builder: (_, v, child) => Opacity(
          opacity: v,
          child: Transform(
            alignment: Alignment.topCenter,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.001)
              ..setTranslationRaw(0, 24 * (1 - v), 0)
              ..rotateX(0.12 * (1 - v)),
            child: child,
          ),
        ),
      );
}

/// Raised, layered card used across screens.
class Panel extends StatelessWidget {
  const Panel({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Rise(
        child: Container(
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: T.m),
          padding: const EdgeInsets.all(T.l),
          decoration: BoxDecoration(
            gradient: cardGradient(context),
            borderRadius: BorderRadius.circular(T.radius),
            border: Border.all(color: C.ivory.withAlpha(90)),
            boxShadow: [BoxShadow(color: C.black.withAlpha(50), blurRadius: 24, offset: const Offset(0, 12))],
          ),
          child: Material(type: MaterialType.transparency, child: child),
        ),
      );
}

/// Pages swing in from depth.
class DepthTransition extends PageTransitionsBuilder {
  const DepthTransition();
  @override
  Widget buildTransitions<V>(PageRoute<V> route, BuildContext context, Animation<double> a, Animation<double> b, Widget child) {
    if (MediaQuery.of(context).disableAnimations) return child;
    return AnimatedBuilder(
      animation: a,
      child: child,
      builder: (context, child) {
        final v = T.curve.transform(a.value);
        return Opacity(
          opacity: v,
          child: Transform(
            alignment: Alignment.centerLeft,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.001)
              ..setTranslationRaw(60 * (1 - v), 0, 0)
              ..rotateY(-0.18 * (1 - v)),
            child: child,
          ),
        );
      },
    );
  }
}

/// Empty screen artwork: stacked, tilted tiles.
class Empty extends StatelessWidget {
  const Empty(this.message, {super.key});
  final String message;
  @override
  Widget build(BuildContext context) => Rise(
        child: Padding(
          padding: const EdgeInsets.all(T.xl),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(
              width: 140,
              height: 120,
              child: Stack(alignment: Alignment.center, children: [
                for (final (turn, color) in [(-0.25, C.slate), (0.18, C.silver), (0.0, C.lime)])
                  Transform.rotate(
                    angle: turn,
                    child: Container(
                      width: 84,
                      height: 84,
                      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(20), boxShadow: [BoxShadow(color: C.black.withAlpha(60), blurRadius: 14, offset: const Offset(0, 8))]),
                    ),
                  ),
                const Icon(Icons.add, size: 36, color: C.black),
              ]),
            ),
            Text(message, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
          ]),
        ),
      );
}
