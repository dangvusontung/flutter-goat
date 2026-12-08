import 'package:flutter/material.dart';

const ink = Color(0xff151226);
const coral = Color(0xffff906e);
const panel = Color(0xff27223e);
const line = Color(0xff54496c);

/// Semantic colours shared by career screens and docs/design/tokens.json.
abstract final class CareerPalette {
  static const lavender = Color(0xffc6b3ff);
  static const gold = Color(0xffffdc9d);
  static const rating = Color(0xffffdb9f);
  static const energy = Color(0xffffdc72);
  static const form = Color(0xff88ead5);
  static const muted = Color(0xffdacdf7);
  static const selected = Color(0xff703c42);
}

ThemeData careerTheme() {
  final scheme =
      ColorScheme.fromSeed(
        seedColor: const Color(0xff8465ce),
        brightness: Brightness.dark,
      ).copyWith(
        primary: coral,
        onPrimary: ink,
        surface: ink,
        surfaceContainer: panel,
        surfaceContainerLow: panel,
        outlineVariant: line,
        secondary: CareerPalette.lavender,
      );
  final shape = const BeveledRectangleBorder(
    borderRadius: BorderRadius.only(
      topLeft: Radius.circular(11),
      bottomRight: Radius.circular(11),
    ),
  );
  final base = ThemeData(colorScheme: scheme, fontFamily: 'Nunito');
  return base.copyWith(
    scaffoldBackgroundColor: ink,
    chipTheme: base.chipTheme.copyWith(
      shape: shape,
      backgroundColor: panel,
      selectedColor: CareerPalette.selected,
      checkmarkColor: coral,
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      linearTrackColor: line,
    ),
    dataTableTheme: DataTableThemeData(
      headingRowColor: WidgetStatePropertyAll(panel),
      headingTextStyle: const TextStyle(
        fontFamily: 'Nunito',
        color: coral,
        fontWeight: FontWeight.w700,
      ),
    ),

    textTheme: base.textTheme.copyWith(
      bodyMedium: base.textTheme.bodyMedium!.copyWith(
        fontSize: 15,
        fontWeight: FontWeight.w500,
        letterSpacing: 0,
      ),
      bodySmall: base.textTheme.bodySmall!.copyWith(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        letterSpacing: 0,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
      labelLarge: base.textTheme.labelLarge!.copyWith(
        fontSize: 15,
        fontWeight: FontWeight.w600,
      ),
      titleLarge: base.textTheme.titleLarge!.copyWith(
        fontSize: 26,
        height: 1.1,
        fontFamily: 'Lilita',
        fontFamilyFallback: const ['Nunito'],
        fontWeight: FontWeight.w400,
      ),
      titleMedium: base.textTheme.titleMedium!.copyWith(
        fontSize: 18,
        fontWeight: FontWeight.w700,
      ),
    ),
    appBarTheme: const AppBarThemeData(
      backgroundColor: ink,
      centerTitle: false,
    ),
    tabBarTheme: const TabBarThemeData(
      labelColor: ink,
      unselectedLabelColor: CareerPalette.muted,
      indicatorSize: TabBarIndicatorSize.tab,
      indicator: ShapeDecoration(
        color: coral,
        shape: BeveledRectangleBorder(
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(9),
            bottomRight: Radius.circular(9),
          ),
        ),
      ),
      labelStyle: TextStyle(
        fontFamily: 'Nunito',
        fontSize: 15,
        fontWeight: FontWeight.w700,
      ),
      indicatorColor: coral,
      dividerColor: line,
    ),
    cardTheme: CardThemeData(
      color: panel,
      elevation: 0,
      shape: shape.copyWith(side: const BorderSide(color: line)),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: panel,
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(4),
        borderSide: const BorderSide(color: line),
      ),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(4)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: shape,
        minimumSize: const Size(64, 48),
        textStyle: const TextStyle(
          fontFamily: 'Nunito',
          fontSize: 15,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: shape,
        minimumSize: const Size(64, 48),
      ),
    ),
  );
}

// Map yellow-green highlights to warm orange and teal shadows to blue.
// Each RGB row sums to one to keep neutral tones unchanged.
const careerArt = ColorFilter.matrix([
  .85,
  .35,
  -.20,
  0,
  0,
  .25,
  .24,
  .51,
  0,
  0,
  -.20,
  .44,
  .76,
  0,
  0,
  0,
  0,
  0,
  1,
  0,
]);

class CareerBanner extends StatelessWidget {
  const CareerBanner({
    super.key,
    required this.caption,
    required this.child,
    this.actionArt = false,
  });
  final String caption;
  final Widget child;
  final bool actionArt;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 12),
    clipBehavior: Clip.antiAlias,
    child: Stack(
      children: [
        Positioned.fill(
          child: Align(
            alignment: Alignment.centerRight,
            child: SizedBox(
              width: 265,
              height: double.infinity,
              child: actionArt
                  ? ColorFiltered(
                      colorFilter: careerArt,
                      child: Image.asset(
                        'assets/career/volley.png',
                        fit: BoxFit.cover,
                        alignment: Alignment.topCenter,
                        excludeFromSemantics: true,
                      ),
                    )
                  : Image.asset(
                      'assets/career/entrance.webp',
                      fit: BoxFit.cover,
                      alignment: const Alignment(0, -.36),
                      excludeFromSemantics: true,
                    ),
            ),
          ),
        ),
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  panel,
                  panel.withValues(alpha: .91),
                  ink.withValues(alpha: .55),
                ],
                stops: const [0, .38, 1],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                caption,
                style: const TextStyle(
                  color: coral,
                  fontWeight: FontWeight.w400,
                  fontSize: 16,
                  letterSpacing: 1.5,
                  fontFamily: 'Lilita',
                  fontFamilyFallback: ['Nunito'],
                ),
              ),
              const SizedBox(height: 6),
              DefaultTextStyle.merge(
                style: const TextStyle(color: Colors.white),
                child: child,
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
