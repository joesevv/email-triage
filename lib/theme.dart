import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'models/triage_report.dart';

/// Design tokens translated from the meta-ui stylesheet.
///
/// meta-ui is flat, minimal and iOS-flavoured: Apple red on white, Lato at
/// heavy weights, 5px radii and zero elevation. There is no dark mode.
class MetaColors {
  const MetaColors._();

  /// The signature Apple red.
  static const Color primary = Color(0xFFFF3B30);

  /// meta-ui buttons sit at 85% alpha and go full-strength on press/hover.
  static const Color primaryFill = Color(0xD9FF3B30);
  static const Color onPrimary = Color(0xFFFFFFFF);

  /// Dark navy secondary.
  static const Color secondary = Color(0xFF172B4D);
  static const Color error = Color(0xFFDC3545);
  static const Color success = Color(0xFF1B7052);
  static const Color warning = Color(0xFFFF9204);
  static const Color info = Color(0xFF696B79);

  static const Color text = Color(0xFF3F4049);
  static const Color mutedText = Color(0xFF5A5A5A);
  static const Color background = Color(0xFFFFFFFF);
  static const Color border = Color(0xFFD3D3D3);

  /// Soft chip/badge fills, taken from the library's alert palette.
  static const Color orangeBg = Color(0xFFFFE7C5);
  static const Color greenBg = Color(0xFF84F1C9);
  static const Color redBg = Color(0xFFFCC5C5);
  static const Color greyBg = Color(0xFFEAEAEC);
}

/// Shape tokens: 5px radius everywhere, 1px hairline borders, flat surfaces.
class MetaShape {
  const MetaShape._();

  static const double radius = 5;
  static const BorderRadius borderRadius = BorderRadius.all(
    Radius.circular(radius),
  );
  static const RoundedRectangleBorder rounded = RoundedRectangleBorder(
    borderRadius: borderRadius,
  );
  static const BorderSide hairline = BorderSide(
    color: MetaColors.border,
    width: 1,
  );

  /// The library's card shadow, tastefully lightened. The only shadow in the
  /// app — everything else is elevation 0.
  static const List<BoxShadow> cardShadow = <BoxShadow>[
    BoxShadow(
      offset: Offset(0, 3),
      blurRadius: 10,
      color: Color(0x26000000), // 15% black
    ),
  ];
}

/// A foreground/background pair driving a category's chips, section accent and
/// count badge.
class CategoryColors {
  final Color fg;
  final Color bg;

  const CategoryColors({required this.fg, required this.bg});
}

/// The category colour map.
const Map<TriageCategory, CategoryColors> kCategoryColors =
    <TriageCategory, CategoryColors>{
      TriageCategory.deadline: CategoryColors(
        fg: MetaColors.warning,
        bg: MetaColors.orangeBg,
      ),
      TriageCategory.importantPerson: CategoryColors(
        fg: MetaColors.secondary,
        bg: MetaColors.greyBg,
      ),
      TriageCategory.lifeUpdate: CategoryColors(
        fg: MetaColors.success,
        bg: MetaColors.greenBg,
      ),
      TriageCategory.likelySpam: CategoryColors(
        fg: MetaColors.error,
        bg: MetaColors.redBg,
      ),
      TriageCategory.other: CategoryColors(
        fg: MetaColors.info,
        bg: MetaColors.greyBg,
      ),
    };

CategoryColors categoryColorsFor(TriageCategory category) =>
    kCategoryColors[category]!;

/// Lato at meta-ui's weights. Sizes are scaled down from the library's
/// oversized web scale to something sane on a phone.
TextTheme _metaTextTheme(TextTheme base) {
  final TextTheme lato = GoogleFonts.latoTextTheme(base);
  return lato.copyWith(
    // Screen title.
    headlineMedium: lato.headlineMedium?.copyWith(
      fontSize: 28,
      fontWeight: FontWeight.w900,
      color: MetaColors.text,
    ),
    // Section headers.
    titleLarge: lato.titleLarge?.copyWith(
      fontSize: 20,
      fontWeight: FontWeight.w900,
      color: MetaColors.text,
    ),
    // Card titles / sender names.
    titleMedium: lato.titleMedium?.copyWith(
      fontSize: 16,
      fontWeight: FontWeight.w700,
      color: MetaColors.text,
    ),
    titleSmall: lato.titleSmall?.copyWith(
      fontSize: 14,
      fontWeight: FontWeight.w700,
      color: MetaColors.text,
    ),
    // Readable body copy (synopsis).
    bodyLarge: lato.bodyLarge?.copyWith(
      fontSize: 16,
      fontWeight: FontWeight.w400,
      height: 1.45,
      color: MetaColors.text,
    ),
    bodyMedium: lato.bodyMedium?.copyWith(
      fontSize: 14,
      fontWeight: FontWeight.w400,
      color: MetaColors.text,
    ),
    // Captions.
    bodySmall: lato.bodySmall?.copyWith(
      fontSize: 12,
      fontWeight: FontWeight.w400,
      color: MetaColors.mutedText,
    ),
    labelLarge: lato.labelLarge?.copyWith(
      fontSize: 18,
      fontWeight: FontWeight.w400,
    ),
    labelSmall: lato.labelSmall?.copyWith(
      fontSize: 12,
      fontWeight: FontWeight.w700,
      letterSpacing: 0,
    ),
  );
}

/// meta-ui `.btn`: white 18px/400 text, min width 120, 12v/20h padding,
/// 5px radius, no elevation, no border. The fill swap (85% alpha at rest,
/// full-strength red when pressed or hovered) is the only press feedback.
ButtonStyle _metaFilledButtonStyle() {
  return ButtonStyle(
    backgroundColor: WidgetStateProperty.resolveWith<Color>((
      Set<WidgetState> states,
    ) {
      if (states.contains(WidgetState.disabled)) {
        return MetaColors.primary.withValues(alpha: 0.38);
      }
      if (states.contains(WidgetState.pressed) ||
          states.contains(WidgetState.hovered) ||
          states.contains(WidgetState.focused)) {
        return MetaColors.primary;
      }
      return MetaColors.primaryFill;
    }),
    foregroundColor: WidgetStateProperty.all<Color>(MetaColors.onPrimary),
    // The background swap is the feedback; suppress the Material ink wash.
    overlayColor: WidgetStateProperty.all<Color>(Colors.transparent),
    elevation: WidgetStateProperty.all<double>(0),
    shadowColor: WidgetStateProperty.all<Color>(Colors.transparent),
    surfaceTintColor: WidgetStateProperty.all<Color>(Colors.transparent),
    side: WidgetStateProperty.all<BorderSide>(BorderSide.none),
    shape: WidgetStateProperty.all<OutlinedBorder>(MetaShape.rounded),
    padding: WidgetStateProperty.all<EdgeInsetsGeometry>(
      const EdgeInsets.symmetric(vertical: 12, horizontal: 20),
    ),
    minimumSize: WidgetStateProperty.all<Size>(const Size(120, 48)),
    textStyle: WidgetStateProperty.all<TextStyle>(
      GoogleFonts.lato(fontSize: 18, fontWeight: FontWeight.w400),
    ),
  );
}

/// Outlined secondary action: transparent fill, 1px solid primary, red text.
ButtonStyle _metaOutlinedButtonStyle() {
  return ButtonStyle(
    backgroundColor: WidgetStateProperty.resolveWith<Color>((
      Set<WidgetState> states,
    ) {
      if (states.contains(WidgetState.pressed) ||
          states.contains(WidgetState.hovered) ||
          states.contains(WidgetState.focused)) {
        return MetaColors.primary.withValues(alpha: 0.08);
      }
      return Colors.transparent;
    }),
    foregroundColor: WidgetStateProperty.all<Color>(MetaColors.primary),
    overlayColor: WidgetStateProperty.all<Color>(Colors.transparent),
    elevation: WidgetStateProperty.all<double>(0),
    shadowColor: WidgetStateProperty.all<Color>(Colors.transparent),
    surfaceTintColor: WidgetStateProperty.all<Color>(Colors.transparent),
    side: WidgetStateProperty.all<BorderSide>(
      const BorderSide(color: MetaColors.primary, width: 1),
    ),
    shape: WidgetStateProperty.all<OutlinedBorder>(MetaShape.rounded),
    padding: WidgetStateProperty.all<EdgeInsetsGeometry>(
      const EdgeInsets.symmetric(vertical: 12, horizontal: 20),
    ),
    minimumSize: WidgetStateProperty.all<Size>(const Size(120, 48)),
    textStyle: WidgetStateProperty.all<TextStyle>(
      GoogleFonts.lato(fontSize: 18, fontWeight: FontWeight.w400),
    ),
  );
}

/// The one and only theme — meta-ui has no dark mode.
ThemeData buildMetaTheme() {
  final ThemeData base = ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
  );
  final TextTheme textTheme = _metaTextTheme(base.textTheme);

  return base.copyWith(
    colorScheme: const ColorScheme.light(
      primary: MetaColors.primary,
      onPrimary: MetaColors.onPrimary,
      secondary: MetaColors.secondary,
      onSecondary: MetaColors.onPrimary,
      error: MetaColors.error,
      onError: MetaColors.onPrimary,
      surface: MetaColors.background,
      onSurface: MetaColors.text,
    ),
    scaffoldBackgroundColor: MetaColors.background,
    canvasColor: MetaColors.background,
    textTheme: textTheme,
    primaryTextTheme: textTheme,
    dividerColor: MetaColors.border,
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    dividerTheme: const DividerThemeData(
      color: MetaColors.border,
      thickness: 1,
      space: 1,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: MetaColors.background,
      foregroundColor: MetaColors.text,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: textTheme.titleLarge,
      shape: const Border(bottom: MetaShape.hairline),
    ),
    cardTheme: const CardThemeData(
      color: MetaColors.background,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: MetaShape.rounded,
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: _metaFilledButtonStyle(),
    ),
    filledButtonTheme: FilledButtonThemeData(style: _metaFilledButtonStyle()),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: _metaOutlinedButtonStyle(),
    ),
    iconTheme: const IconThemeData(color: MetaColors.text, size: 22),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: MetaColors.secondary,
      contentTextStyle: GoogleFonts.lato(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        color: MetaColors.onPrimary,
      ),
      actionTextColor: MetaColors.onPrimary,
      elevation: 0,
      behavior: SnackBarBehavior.floating,
      shape: MetaShape.rounded,
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: MetaColors.primary,
      linearTrackColor: MetaColors.greyBg,
      circularTrackColor: MetaColors.greyBg,
    ),
  );
}
