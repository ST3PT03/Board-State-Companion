import 'package:flutter/material.dart';

import '../../domain/models/token_group.dart';

/// Physical playmat surface and card-frame craft style paired with each theme.
enum PlaymatStyle {
  neopreneBronze,
  linenOldBorder,
  carbonMatrix,
  orbitalAlloy,
}

/// Selectable visual theme palettes for Board State Companion.
enum AppThemePalette {
  gildedObsidian(
    id: 'gildedObsidian',
    label: 'Neoprene & Bronze',
    subtitle: 'Stitched Dark Playmat & Forged Bronze',
    brightness: Brightness.dark,
    playmatStyle: PlaymatStyle.neopreneBronze,
    useSerifTitles: true,
    background: Color(0xFF151618),
    surface: Color(0xFF1D1A16),
    surfaceElevated: Color(0xFF29231C),
    primaryAccent: Color(0xFFC69C4E),
    secondaryAccent: Color(0xFFE5C16C),
    badgeGold: Color(0xFFC69C4E),
    buffEmerald: Color(0xFF34D399),
    dangerCrimson: Color(0xFFE05A47),
    frameBorderPrimary: Color(0xFF9C7A42),
    frameBorderSecondary: Color(0xFF5B4321),
    stitchColor: Color(0xFFB28A48),
    onSurfaceColor: Color(0xFFF2E7CE),
    bannerGradient: [Color(0xFFC69C4E), Color(0xFF8A6A35), Color(0xFF3B2D18)],
  ),
  planarDaylight(
    id: 'planarDaylight',
    label: 'Linen & Old-Border',
    subtitle: 'Woven Daylight Mat & Sepia Ink Frames',
    brightness: Brightness.light,
    playmatStyle: PlaymatStyle.linenOldBorder,
    useSerifTitles: true,
    background: Color(0xFFDDD2BC),
    surface: Color(0xFFEFE5CF),
    surfaceElevated: Color(0xFFE3D4B6),
    primaryAccent: Color(0xFF8C2D19),
    secondaryAccent: Color(0xFF5C4428),
    badgeGold: Color(0xFFA67C37),
    buffEmerald: Color(0xFF2E6F40),
    dangerCrimson: Color(0xFF9E2A2B),
    frameBorderPrimary: Color(0xFF4A351E),
    frameBorderSecondary: Color(0xFFD9C49B),
    stitchColor: Color(0xFF4A351E),
    onSurfaceColor: Color(0xFF2B1E11),
    bannerGradient: [Color(0xFF8C2D19), Color(0xFFA67C37), Color(0xFF4A351E)],
  ),
  aetherpunkCyber(
    id: 'aetherpunkCyber',
    label: 'Carbon Matrix HUD',
    subtitle: 'Tactical Carbon Weave & Titanium Frames',
    brightness: Brightness.dark,
    playmatStyle: PlaymatStyle.carbonMatrix,
    useSerifTitles: false,
    background: Color(0xFF0D1014),
    surface: Color(0xFF141920),
    surfaceElevated: Color(0xFF1C232D),
    primaryAccent: Color(0xFF38BDF8),
    secondaryAccent: Color(0xFF5EEAD4),
    badgeGold: Color(0xFF38BDF8),
    buffEmerald: Color(0xFF34D399),
    dangerCrimson: Color(0xFFF43F5E),
    frameBorderPrimary: Color(0xFF334155),
    frameBorderSecondary: Color(0xFF1E293B),
    stitchColor: Color(0xFF38BDF8),
    onSurfaceColor: Color(0xFFF1F5F9),
    bannerGradient: [Color(0xFF38BDF8), Color(0xFF1E293B), Color(0xFF5EEAD4)],
  ),
  orbitalAlloy(
    id: 'orbitalAlloy',
    label: 'Orbital Alloy',
    subtitle: 'Light Aerospace Grid & Anodized Frames',
    brightness: Brightness.light,
    playmatStyle: PlaymatStyle.orbitalAlloy,
    useSerifTitles: false,
    background: Color(0xFFE6EBF2),
    surface: Color(0xFFF5F7FA),
    surfaceElevated: Color(0xFFDCE3EC),
    primaryAccent: Color(0xFF0284C7),
    secondaryAccent: Color(0xFF0EA5E9),
    badgeGold: Color(0xFF0284C7),
    buffEmerald: Color(0xFF059669),
    dangerCrimson: Color(0xFFE11D48),
    frameBorderPrimary: Color(0xFF94A3B8),
    frameBorderSecondary: Color(0xFFCBD5E1),
    stitchColor: Color(0xFF0284C7),
    onSurfaceColor: Color(0xFF0F172A),
    bannerGradient: [Color(0xFF0284C7), Color(0xFF64748B), Color(0xFFCBD5E1)],
  );

  const AppThemePalette({
    required this.id,
    required this.label,
    required this.subtitle,
    required this.brightness,
    required this.playmatStyle,
    required this.useSerifTitles,
    required this.background,
    required this.surface,
    required this.surfaceElevated,
    required this.primaryAccent,
    required this.secondaryAccent,
    required this.badgeGold,
    required this.buffEmerald,
    required this.dangerCrimson,
    required this.frameBorderPrimary,
    required this.frameBorderSecondary,
    required this.stitchColor,
    required this.onSurfaceColor,
    required this.bannerGradient,
  });

  final String id;
  final String label;
  final String subtitle;
  final Brightness brightness;
  final PlaymatStyle playmatStyle;
  final bool useSerifTitles;
  final Color background;
  final Color surface;
  final Color surfaceElevated;
  final Color primaryAccent;
  final Color secondaryAccent;
  final Color badgeGold;
  final Color buffEmerald;
  final Color dangerCrimson;
  final Color frameBorderPrimary;
  final Color frameBorderSecondary;
  final Color stitchColor;
  final Color onSurfaceColor;
  final List<Color> bannerGradient;

  bool get isDark => brightness == Brightness.dark;

  static AppThemePalette fromId(String? rawId, {ThemeMode? fallbackMode}) {
    if (rawId != null) {
      for (final p in AppThemePalette.values) {
        if (p.id == rawId) return p;
      }
    }
    if (fallbackMode == ThemeMode.light) {
      return AppThemePalette.planarDaylight;
    }
    return AppThemePalette.gildedObsidian;
  }
}

/// High-contrast tabletop themes, Lotus-inspired vibrant palettes, and MTG mana
/// color helpers for Board State Companion.
class AppTheme {
  AppTheme._();

  static const Color background = Color(0xFF151618);
  static const Color surface = Color(0xFF1D1A16);
  static const Color surfaceElevated = Color(0xFF29231C);

  static const Color lightBackground = Color(0xFFDDD2BC);
  static const Color lightSurface = Color(0xFFEFE5CF);
  static const Color lightSurfaceElevated = Color(0xFFE3D4B6);

  static const Color accentGold = Color(0xFFC69C4E);
  static const Color accentGoldLight = Color(0xFF8C2D19);
  static const Color lotusPink = Color(0xFFFF2E93);
  static const Color lotusCyan = Color(0xFF38BDF8);
  static const Color lotusViolet = Color(0xFF8B5CF6);
  static const Color buffEmerald = Color(0xFF34D399);
  static const Color dangerCrimson = Color(0xFFE05A47);

  /// Builds a complete Material 3 [ThemeData] for the given [AppThemePalette]
  /// with crisp tabletop typography and tabular figures for across-the-table legibility.
  static ThemeData forPalette(AppThemePalette palette) {
    final isDark = palette.isDark;
    final base = isDark
        ? ThemeData.dark(useMaterial3: true)
        : ThemeData.light(useMaterial3: true);

    final onSurfaceColor = palette.onSurfaceColor;
    final titleFont = palette.useSerifTitles ? 'serif' : null;

    final textTheme = base.textTheme.copyWith(
      displayLarge: base.textTheme.displayLarge?.copyWith(
        fontWeight: FontWeight.w900,
        letterSpacing: -1.0,
        color: onSurfaceColor,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
      displayMedium: base.textTheme.displayMedium?.copyWith(
        fontWeight: FontWeight.w900,
        letterSpacing: -0.8,
        color: onSurfaceColor,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
      headlineMedium: base.textTheme.headlineMedium?.copyWith(
        fontFamily: titleFont,
        fontWeight: FontWeight.w900,
        letterSpacing: -0.3,
        color: onSurfaceColor,
      ),
      titleLarge: base.textTheme.titleLarge?.copyWith(
        fontFamily: titleFont,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.1,
        color: onSurfaceColor,
      ),
      titleMedium: base.textTheme.titleMedium?.copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: 0.1,
        color: onSurfaceColor,
      ),
      bodyLarge: base.textTheme.bodyLarge?.copyWith(
        fontWeight: FontWeight.w600,
        color: onSurfaceColor,
      ),
      labelLarge: base.textTheme.labelLarge?.copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: 0.3,
      ),
    );

    return base.copyWith(
      scaffoldBackgroundColor: palette.background,
      textTheme: textTheme,
      colorScheme: ColorScheme.fromSeed(
        seedColor: palette.primaryAccent,
        brightness: palette.brightness,
        surface: palette.surface,
        onSurface: onSurfaceColor,
        primary: palette.primaryAccent,
        secondary: palette.secondaryAccent,
        tertiary: palette.badgeGold,
        error: palette.dangerCrimson,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: palette.surface,
        foregroundColor: onSurfaceColor,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: palette.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: palette.frameBorderPrimary
                .withValues(alpha: isDark ? 0.38 : 0.28),
            width: 1.0,
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: palette.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: palette.primaryAccent.withValues(alpha: 0.35),
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: palette.surfaceElevated,
        contentTextStyle: TextStyle(
          color: onSurfaceColor,
          fontWeight: FontWeight.w700,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  static ThemeData dark([
    AppThemePalette palette = AppThemePalette.gildedObsidian,
  ]) {
    final effective =
        palette.isDark ? palette : AppThemePalette.gildedObsidian;
    return forPalette(effective);
  }

  static ThemeData light([
    AppThemePalette palette = AppThemePalette.planarDaylight,
  ]) {
    final effective =
        !palette.isDark ? palette : AppThemePalette.planarDaylight;
    return forPalette(effective);
  }

  /// Returns a vibrant primary accent border/badge color for a token's MTG color identity.
  static Color accentForColors(List<MtgColor> colors) {
    if (colors.length > 1) {
      return const Color(0xFFFFC83B); // Vibrant Multicolor Lotus Gold
    }
    final single = colors.isEmpty ? MtgColor.colorless : colors.first;
    return pipFillColor(single);
  }

  /// Vibrant Lotus-style gradient pair for a token's MTG color identity.
  static List<Color> gradientForColors(List<MtgColor> colors) {
    if (colors.length > 1) {
      return const [Color(0xFFFFC83B), Color(0xFFFF2E93)];
    }
    final single = colors.isEmpty ? MtgColor.colorless : colors.first;
    return switch (single) {
      MtgColor.white => const [Color(0xFFFFFBEB), Color(0xFFFDE68A)],
      MtgColor.blue => const [Color(0xFF00E5FF), Color(0xFF3B82F6)],
      MtgColor.black => const [Color(0xFFC084FC), Color(0xFF7E22CE)],
      MtgColor.red => const [Color(0xFFFF4D6D), Color(0xFFF97316)],
      MtgColor.green => const [Color(0xFF00F5A0), Color(0xFF10B981)],
      MtgColor.colorless => const [Color(0xFFCBD5E1), Color(0xFF64748B)],
    };
  }

  /// High-visibility vibrant pip fill color for an individual [MtgColor].
  static Color pipFillColor(MtgColor color) {
    return switch (color) {
      MtgColor.white => const Color(0xFFFEF9C3),
      MtgColor.blue => const Color(0xFF38BDF8),
      MtgColor.black => const Color(0xFFC084FC),
      MtgColor.red => const Color(0xFFFF5C77),
      MtgColor.green => const Color(0xFF34D399),
      MtgColor.colorless => const Color(0xFF94A3B8),
    };
  }

  /// Contrast foreground text color inside an [MtgColor] pip.
  static Color pipForegroundColor(MtgColor color) {
    return switch (color) {
      MtgColor.white => const Color(0xFF0F172A),
      MtgColor.blue => const Color(0xFF082F49),
      MtgColor.black => const Color(0xFF1E1B4B),
      MtgColor.red => const Color(0xFF4C0519),
      MtgColor.green => const Color(0xFF052E16),
      MtgColor.colorless => const Color(0xFF0F172A),
    };
  }
}

