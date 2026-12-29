import 'package:material_ui/material_ui.dart';

class LuminColors extends ThemeExtension<LuminColors> {
  final Color canvas;
  final Color sidebarBgTop;
  final Color sidebarBgBottom;
  final Color sidebarBorder;
  final Color glassBgTop;
  final Color glassBgBottom;
  final Color glassBorder;
  final Color segBg;
  final Color segActiveBg;
  final Color cardBg;
  final Color tileBg;
  final Color hoverBg;
  final Color activeBg;
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color accent;
  final Color accentSoft;
  final Color danger;
  final Color hairline;
  final Color topbarVignette;

  const LuminColors({
    required this.canvas,
    required this.sidebarBgTop,
    required this.sidebarBgBottom,
    required this.sidebarBorder,
    required this.glassBgTop,
    required this.glassBgBottom,
    required this.glassBorder,
    required this.segBg,
    required this.segActiveBg,
    required this.cardBg,
    required this.tileBg,
    required this.hoverBg,
    required this.activeBg,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.accent,
    required this.accentSoft,
    required this.danger,
    required this.hairline,
    required this.topbarVignette,
  });

  static const light = LuminColors(
    canvas: Color(0xFFFFFFFF),
    sidebarBgTop: Color(0xD6FFFFFF),
    sidebarBgBottom: Color(0xB8F4F4F8),
    sidebarBorder: Color(0x14000000),
    glassBgTop: Color(0xE0FFFFFF),
    glassBgBottom: Color(0xB3F6F6FA),
    glassBorder: Color(0xE6FFFFFF),
    segBg: Color(0xBDFFFFFF),
    segActiveBg: Color(0xFAFFFFFF),
    cardBg: Color(0xFFF5F5F7),
    tileBg: Color(0xFFF0F0F3),
    hoverBg: Color(0x0E000000),
    activeBg: Color(0x12000000),
    textPrimary: Color(0xFF1D1D1F),
    textSecondary: Color(0xFF6E6E73),
    textTertiary: Color(0xFF8E8E93),
    accent: Color(0xFF007AFF),
    accentSoft: Color(0x24007AFF),
    danger: Color(0xFFFF3B30),
    hairline: Color(0x14000000),
    topbarVignette: Color(0xD9FFFFFF),
  );

  static const dark = LuminColors(
    canvas: Color(0xFF1B1B1D),
    sidebarBgTop: Color(0xCC28282C),
    sidebarBgBottom: Color(0xC21E1E21),
    sidebarBorder: Color(0x1CFFFFFF),
    glassBgTop: Color(0xAD303034),
    glassBgBottom: Color(0xA326262A),
    glassBorder: Color(0x24FFFFFF),
    segBg: Color(0xAD2E2E32),
    segActiveBg: Color(0x2EFFFFFF),
    cardBg: Color(0xFF252528),
    tileBg: Color(0xFF262629),
    hoverBg: Color(0x13FFFFFF),
    activeBg: Color(0x1DFFFFFF),
    textPrimary: Color(0xFFF5F5F7),
    textSecondary: Color(0xFF9A9AA0),
    textTertiary: Color(0xFF6E6E73),
    accent: Color(0xFF3B9EFF),
    accentSoft: Color(0x383B9EFF),
    danger: Color(0xFFFF453A),
    hairline: Color(0x17FFFFFF),
    topbarVignette: Color(0xDB1B1B1D),
  );

  // Lightbox smoked glass tokens (from design principles)
  static const lightboxBg = Color(0xFF0D0D0F);
  static const smokedGlassBg = Color(0x8F141418);
  static const smokedGlassBorder = Color(0x1FFFFFFF);

  static const double sidebarWidth = 226;
  static const double sidebarRadius = 18;
  static const double topbarHeight = 60;
  static const double tileRadius = 10;

  @override
  LuminColors copyWith({Color? canvas}) => this;

  @override
  LuminColors lerp(ThemeExtension<LuminColors>? other, double t) {
    if (other is! LuminColors) return this;
    return LuminColors(
      canvas: Color.lerp(canvas, other.canvas, t)!,
      sidebarBgTop: Color.lerp(sidebarBgTop, other.sidebarBgTop, t)!,
      sidebarBgBottom: Color.lerp(sidebarBgBottom, other.sidebarBgBottom, t)!,
      sidebarBorder: Color.lerp(sidebarBorder, other.sidebarBorder, t)!,
      glassBgTop: Color.lerp(glassBgTop, other.glassBgTop, t)!,
      glassBgBottom: Color.lerp(glassBgBottom, other.glassBgBottom, t)!,
      glassBorder: Color.lerp(glassBorder, other.glassBorder, t)!,
      segBg: Color.lerp(segBg, other.segBg, t)!,
      segActiveBg: Color.lerp(segActiveBg, other.segActiveBg, t)!,
      cardBg: Color.lerp(cardBg, other.cardBg, t)!,
      tileBg: Color.lerp(tileBg, other.tileBg, t)!,
      hoverBg: Color.lerp(hoverBg, other.hoverBg, t)!,
      activeBg: Color.lerp(activeBg, other.activeBg, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textTertiary: Color.lerp(textTertiary, other.textTertiary, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentSoft: Color.lerp(accentSoft, other.accentSoft, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      hairline: Color.lerp(hairline, other.hairline, t)!,
      topbarVignette: Color.lerp(topbarVignette, other.topbarVignette, t)!,
    );
  }
}

ThemeData buildLuminTheme(Brightness brightness) {
  final isDark = brightness == Brightness.dark;
  final c = isDark ? LuminColors.dark : LuminColors.light;
  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    scaffoldBackgroundColor: c.canvas,
    colorScheme: ColorScheme.fromSeed(
      seedColor: c.accent,
      brightness: brightness,
      surface: c.canvas,
    ),
    fontFamilyFallback: const [
      'SF Pro Text',
      'PingFang SC',
      'Hiragino Sans GB',
      'Helvetica Neue',
    ],
    extensions: [c],
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    hoverColor: c.hoverBg,
  );
}

extension LuminThemeContext on BuildContext {
  LuminColors get lc => Theme.of(this).extension<LuminColors>() ?? LuminColors.light;
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
}

class LuminSpace {
  LuminSpace._();

  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;

  static const double pageXDesktop = 20;
  static const double pageXMobile = 12;
  static const double gridGapDesktop = 8;
  static const double gridGapMobile = 4;

  static bool isCompact(BuildContext context) =>
      MediaQuery.sizeOf(context).width < 600;

  static double pageX(BuildContext context) =>
      isCompact(context) ? pageXMobile : pageXDesktop;

  static double gridGap(BuildContext context) =>
      isCompact(context) ? gridGapMobile : gridGapDesktop;

  static double pageTop(BuildContext context) =>
      MediaQuery.paddingOf(context).top + LuminColors.topbarHeight + md;
}

class LuminRadius {
  LuminRadius._();

  static const double sm = 8;
  static const double tile = 10;
  static const double control = 10;
  static const double card = 16;
  static const double sidebar = 18;
  static const double pill = 999;
}
