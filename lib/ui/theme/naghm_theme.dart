import 'package:material_ui/material_ui.dart';

// ─────────────────────────────────────────────────────────────
// Naghm "Electric Aura" design system — tokens ported 1:1 from
// the Stitch design export (Tailwind config in the HTML head).
// ─────────────────────────────────────────────────────────────

/// Solid color tokens (dark is the hero theme; light uses the
/// `light-*` palette from the design).
abstract final class NaghmColors {
  // ── Dark palette ──
  static const darkBackground = Color(0xFF11131F);
  static const darkSurfaceDim = Color(0xFF11131F);
  static const darkSurfaceBright = Color(0xFF373846);
  static const darkSurfaceLowest = Color(0xFF0B0D19);
  static const darkSurfaceLow = Color(0xFF191B27);
  static const darkSurface = Color(0xFF1D1F2B);
  static const darkSurfaceHigh = Color(0xFF272936);
  static const darkSurfaceHighest = Color(0xFF323441);
  static const darkOnSurface = Color(0xFFE1E1F3);
  static const darkOnSurfaceVariant = Color(0xFFCCC3D7);
  static const darkOutline = Color(0xFF958DA1);
  static const darkOutlineVariant = Color(0xFF4A4455);

  static const darkPrimary = Color(0xFFD3BBFF);
  static const darkOnPrimary = Color(0xFF3F008D);
  static const darkPrimaryContainer = Color(0xFF6D28D9);
  static const darkOnPrimaryContainer = Color(0xFFDAC5FF);
  static const darkSecondary = Color(0xFF4CD7F6);
  static const darkOnSecondary = Color(0xFF003640);
  static const darkSecondaryContainer = Color(0xFF03B5D3);
  static const darkOnSecondaryContainer = Color(0xFF00424E);
  static const darkTertiary = Color(0xFFFFB0CD);
  static const darkOnTertiary = Color(0xFF640039);
  static const darkTertiaryContainer = Color(0xFFAB0467);
  static const darkOnTertiaryContainer = Color(0xFFFFBCD4);
  static const darkError = Color(0xFFFFB4AB);
  static const darkOnError = Color(0xFF690005);
  static const darkErrorContainer = Color(0xFF93000A);
  static const darkOnErrorContainer = Color(0xFFFFDAD6);

  // ── Light palette ──
  static const lightBackground = Color(0xFFFBF8FF);
  static const lightSurfaceDim = Color(0xFFD8D9EA);
  static const lightSurfaceBright = Color(0xFFFBF8FF);
  static const lightSurfaceLowest = Color(0xFFFFFFFF);
  static const lightSurfaceLow = Color(0xFFF4F2FF);
  static const lightSurface = Color(0xFFEDECFE);
  static const lightSurfaceHigh = Color(0xFFE7E7F8);
  static const lightSurfaceHighest = Color(0xFFE1E1F3);
  static const lightOnSurface = Color(0xFF191B27);
  static const lightOnSurfaceVariant = Color(0xFF4A4455);
  static const lightOutline = Color(0xFF7B7486);
  static const lightOutlineVariant = Color(0xFFCCC3D7);

  static const lightPrimary = Color(0xFF5300B7);
  static const lightOnPrimary = Color(0xFFFFFFFF);
  static const lightPrimaryContainer = Color(0xFF6D28D9);
  static const lightOnPrimaryContainer = Color(0xFFDAC5FF);
  static const lightSecondary = Color(0xFF00687A);
  static const lightOnSecondary = Color(0xFFFFFFFF);
  static const lightSecondaryContainer = Color(0xFF57DFFE);
  static const lightOnSecondaryContainer = Color(0xFF006172);
  static const lightTertiary = Color(0xFF81004C);
  static const lightOnTertiary = Color(0xFFFFFFFF);
  static const lightTertiaryContainer = Color(0xFFAB0467);
  static const lightOnTertiaryContainer = Color(0xFFFFBCD4);
  static const lightError = Color(0xFFBA1A1A);
  static const lightOnError = Color(0xFFFFFFFF);
  static const lightErrorContainer = Color(0xFFFFDAD6);
  static const lightOnErrorContainer = Color(0xFF93000A);

  // ── Signature gradient stops ──
  static const violet = Color(0xFF7C3AED);
  static const violetDeep = Color(0xFF6D28D9);
  static const cyan = Color(0xFF06B6D4);
  static const cyanDeep = Color(0xFF0E7490);
  static const pink = Color(0xFFEC4899);
  static const frameDarkA = Color(0xFF231942);
  static const frameDarkB = Color(0xFF13293D);
  static const folderDarkA = Color(0xFF251A47);
  static const trackDarkA = Color(0xFF241B42);
  static const miniDarkA = Color(0xFF22193F);
  static const miniDarkB = Color(0xFF15283C);
}

/// Gradients and non-solid tokens that vary by brightness.
@immutable
class NaghmPalette extends ThemeExtension<NaghmPalette> {
  const NaghmPalette({
    required this.accent,
    required this.action,
    required this.topGlow,
    required this.artworkFrame,
    required this.folderCard,
    required this.trackRowActive,
    required this.miniPlayer,
    required this.progressTrack,
  });

  /// Tri-color accent: violet → cyan → pink (progress bars, hero strips).
  final Gradient accent;

  /// Primary action gradient: deep violet → teal (buttons, active chips,
  /// selected nav items) — `to top right` in the design.
  final Gradient action;

  /// Page-backdrop radial violet glow behind the top of every screen.
  final Gradient topGlow;

  /// Now Playing artwork frame (dark only in the design).
  final Gradient artworkFrame;

  /// Folder grid card hero background.
  final Gradient folderCard;

  /// The currently-playing track row highlight.
  final Gradient trackRowActive;

  /// Floating mini-player surface.
  final Gradient miniPlayer;

  /// Inactive side of the scrubber track.
  final Color progressTrack;

  static NaghmPalette dark() => const NaghmPalette(
        accent: LinearGradient(
          colors: [
            NaghmColors.violet,
            NaghmColors.cyan,
            NaghmColors.pink,
          ],
        ),
        action: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [NaghmColors.violetDeep, NaghmColors.cyanDeep],
        ),
        topGlow: RadialGradient(
          center: Alignment.topCenter,
          radius: 0.9,
          colors: [Color(0x387C3AED), Color(0x007C3AED)],
          stops: [0.0, 0.58],
        ),
        artworkFrame: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            NaghmColors.frameDarkA,
            NaghmColors.darkSurface,
            NaghmColors.frameDarkB,
          ],
        ),
        folderCard: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            NaghmColors.folderDarkA,
            NaghmColors.darkSurface,
            NaghmColors.frameDarkB,
          ],
        ),
        trackRowActive: LinearGradient(
          colors: [NaghmColors.trackDarkA, NaghmColors.darkSurface],
        ),
        miniPlayer: LinearGradient(
          colors: [NaghmColors.miniDarkA, NaghmColors.darkSurface, NaghmColors.miniDarkB],
        ),
        progressTrack: NaghmColors.darkSurfaceHigh,
      );

  static NaghmPalette light() => const NaghmPalette(
        accent: LinearGradient(
          colors: [
            NaghmColors.violet,
            NaghmColors.cyan,
            NaghmColors.pink,
          ],
        ),
        action: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [NaghmColors.violetDeep, NaghmColors.cyanDeep],
        ),
        topGlow: RadialGradient(
          center: Alignment.topCenter,
          radius: 0.9,
          colors: [Color(0x2E7C3AED), Color(0x007C3AED)],
          stops: [0.0, 0.58],
        ),
        artworkFrame: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            NaghmColors.lightSurfaceLow,
            NaghmColors.lightSurface,
            NaghmColors.lightSurfaceHigh,
          ],
        ),
        folderCard: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFFEFE7FF),
            NaghmColors.lightSurface,
            Color(0xFFE3EEF8),
          ],
        ),
        trackRowActive: LinearGradient(
          colors: [Color(0xFFEFE7FF), NaghmColors.lightSurface],
        ),
        miniPlayer: LinearGradient(
          colors: [Color(0xFFEFE7FF), NaghmColors.lightSurface, Color(0xFFE3EEF8)],
        ),
        progressTrack: NaghmColors.lightSurfaceHigh,
      );

  @override
  NaghmPalette copyWith({
    Gradient? accent,
    Gradient? action,
    Gradient? topGlow,
    Gradient? artworkFrame,
    Gradient? folderCard,
    Gradient? trackRowActive,
    Gradient? miniPlayer,
    Color? progressTrack,
  }) {
    return NaghmPalette(
      accent: accent ?? this.accent,
      action: action ?? this.action,
      topGlow: topGlow ?? this.topGlow,
      artworkFrame: artworkFrame ?? this.artworkFrame,
      folderCard: folderCard ?? this.folderCard,
      trackRowActive: trackRowActive ?? this.trackRowActive,
      miniPlayer: miniPlayer ?? this.miniPlayer,
      progressTrack: progressTrack ?? this.progressTrack,
    );
  }

  @override
  NaghmPalette lerp(ThemeExtension<NaghmPalette>? other, double t) {
    if (other is! NaghmPalette) return this;
    return NaghmPalette(
      accent: Gradient.lerp(accent, other.accent, t)!,
      action: Gradient.lerp(action, other.action, t)!,
      topGlow: Gradient.lerp(topGlow, other.topGlow, t)!,
      artworkFrame: Gradient.lerp(artworkFrame, other.artworkFrame, t)!,
      folderCard: Gradient.lerp(folderCard, other.folderCard, t)!,
      trackRowActive: Gradient.lerp(trackRowActive, other.trackRowActive, t)!,
      miniPlayer: Gradient.lerp(miniPlayer, other.miniPlayer, t)!,
      progressTrack: Color.lerp(progressTrack, other.progressTrack, t)!,
    );
  }
}

/// Font families of the design system. Every style carries `Cairo` as
/// the first fallback so Arabic glyphs resolve to the bundled Arabic
/// face instead of a system font.
abstract final class NaghmFonts {
  static const display = 'Wix Madefor Display';
  static const ui = 'Instrument Sans';
  static const mono = 'Red Hat Mono';
  static const arabic = 'Cairo';
  static const fallback = <String>[arabic];
}

/// The exact type scale from the design (`fontSize / lineHeight`).
abstract final class NaghmText {
  // letterSpacing per type token (size → tracking).
  static double _tracking(double size) => switch (size) {
        40 => -0.75,
        34 => -0.5,
        26 => -0.35,
        22 => -0.25,
        20 => -0.15,
        13 => 0.1,
        12 => 0.25,
        _ => 0,
      };

  static TextStyle _style(
    String family,
    double size,
    double line,
    FontWeight weight,
  ) {
    return TextStyle(
      fontFamily: family,
      fontSize: size,
      height: line / size,
      letterSpacing: _tracking(size),
      fontWeight: weight,
      fontFamilyFallback: NaghmFonts.fallback,
    );
  }

  static TextStyle get displayLg =>
      _style(NaghmFonts.display, 40, 44, FontWeight.w700);
  static TextStyle get displayLgMobile =>
      _style(NaghmFonts.display, 30, 34, FontWeight.w700);
  static TextStyle get headlineLg =>
      _style(NaghmFonts.display, 34, 40, FontWeight.w700);
  static TextStyle get headlineLgMobile =>
      _style(NaghmFonts.display, 26, 32, FontWeight.w700);
  static TextStyle get headlineMd =>
      _style(NaghmFonts.display, 22, 28, FontWeight.w700);
  static TextStyle get titleLg =>
      _style(NaghmFonts.ui, 20, 26, FontWeight.w600);
  static TextStyle get titleMd =>
      _style(NaghmFonts.ui, 16, 22, FontWeight.w700);

  /// عناوين الكروت (تراك/فولدرات): حجم title-md بخط العرض
  /// — التصميم يشغّل `font-headline` مع مقاس title-md.
  static TextStyle get cardTitle =>
      _style(NaghmFonts.display, 16, 22, FontWeight.w700);
  static TextStyle get bodyLg =>
      _style(NaghmFonts.ui, 15, 22, FontWeight.w500);
  static TextStyle get bodyMd =>
      _style(NaghmFonts.ui, 14, 20, FontWeight.w500);
  static TextStyle get labelLg =>
      _style(NaghmFonts.ui, 13, 18, FontWeight.w600);
  static TextStyle get labelSm =>
      _style(NaghmFonts.ui, 12, 14, FontWeight.w600);
  static TextStyle get monoMd =>
      _style(NaghmFonts.mono, 12, 16, FontWeight.w600);
}

/// Spacing scale (`gutter-*` / `page-margin` / `section`).
abstract final class NaghmSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
  static const double section = 40;
  static const double pageMargin = 20;
}

/// Radii for rounded shapes, from the design.
abstract final class NaghmRadii {
  static const double sm = 6;
  static const double md = 10;
  static const double lg = 12;
  static const double xl = 16;
  static const double pill = 9999;
}

/// Motion tokens (`state-change` / `surface-enter` / `surface-exit`).
abstract final class NaghmMotion {
  static const Duration stateChange = Duration(milliseconds: 120);
  static const Duration surfaceEnter = Duration(milliseconds: 240);
  static const Duration surfaceExit = Duration(milliseconds: 160);
  static const Curve stateChangeCurve = Curves.easeOut;
  static const Curve surfaceEnterCurve = Curves.easeOutCubic; // (0.2,0,0,1)
  static const Curve surfaceExitCurve = Curves.easeInCubic; // (0.3,0,1,1)
}

ColorScheme _scheme(Brightness b) {
  final dark = b == Brightness.dark;
  return ColorScheme(
    brightness: b,
    primary: dark ? NaghmColors.darkPrimary : NaghmColors.lightPrimary,
    onPrimary: dark ? NaghmColors.darkOnPrimary : NaghmColors.lightOnPrimary,
    primaryContainer:
        dark ? NaghmColors.darkPrimaryContainer : NaghmColors.lightPrimaryContainer,
    onPrimaryContainer: dark
        ? NaghmColors.darkOnPrimaryContainer
        : NaghmColors.lightOnPrimaryContainer,
    secondary: dark ? NaghmColors.darkSecondary : NaghmColors.lightSecondary,
    onSecondary: dark ? NaghmColors.darkOnSecondary : NaghmColors.lightOnSecondary,
    secondaryContainer: dark
        ? NaghmColors.darkSecondaryContainer
        : NaghmColors.lightSecondaryContainer,
    onSecondaryContainer: dark
        ? NaghmColors.darkOnSecondaryContainer
        : NaghmColors.lightOnSecondaryContainer,
    tertiary: dark ? NaghmColors.darkTertiary : NaghmColors.lightTertiary,
    onTertiary: dark ? NaghmColors.darkOnTertiary : NaghmColors.lightOnTertiary,
    tertiaryContainer: dark
        ? NaghmColors.darkTertiaryContainer
        : NaghmColors.lightTertiaryContainer,
    onTertiaryContainer: dark
        ? NaghmColors.darkOnTertiaryContainer
        : NaghmColors.lightOnTertiaryContainer,
    error: dark ? NaghmColors.darkError : NaghmColors.lightError,
    onError: dark ? NaghmColors.darkOnError : NaghmColors.lightOnError,
    errorContainer:
        dark ? NaghmColors.darkErrorContainer : NaghmColors.lightErrorContainer,
    onErrorContainer: dark
        ? NaghmColors.darkOnErrorContainer
        : NaghmColors.lightOnErrorContainer,
    surface: dark ? NaghmColors.darkBackground : NaghmColors.lightBackground,
    onSurface: dark ? NaghmColors.darkOnSurface : NaghmColors.lightOnSurface,
    surfaceDim: dark ? NaghmColors.darkSurfaceDim : NaghmColors.lightSurfaceDim,
    surfaceBright:
        dark ? NaghmColors.darkSurfaceBright : NaghmColors.lightSurfaceBright,
    surfaceContainerLowest: dark
        ? NaghmColors.darkSurfaceLowest
        : NaghmColors.lightSurfaceLowest,
    surfaceContainerLow:
        dark ? NaghmColors.darkSurfaceLow : NaghmColors.lightSurfaceLow,
    surfaceContainer:
        dark ? NaghmColors.darkSurface : NaghmColors.lightSurface,
    surfaceContainerHigh:
        dark ? NaghmColors.darkSurfaceHigh : NaghmColors.lightSurfaceHigh,
    surfaceContainerHighest: dark
        ? NaghmColors.darkSurfaceHighest
        : NaghmColors.lightSurfaceHighest,
    onSurfaceVariant: dark
        ? NaghmColors.darkOnSurfaceVariant
        : NaghmColors.lightOnSurfaceVariant,
    outline: dark ? NaghmColors.darkOutline : NaghmColors.lightOutline,
    outlineVariant:
        dark ? NaghmColors.darkOutlineVariant : NaghmColors.lightOutlineVariant,
    inverseSurface: dark ? NaghmColors.darkOnSurface : NaghmColors.lightOnSurface,
    onInverseSurface: dark
        ? NaghmColors.darkSurfaceLow
        : NaghmColors.lightSurfaceLow,
    inversePrimary: dark
        ? NaghmColors.darkPrimaryContainer
        : NaghmColors.lightPrimary,
    shadow: const Color(0xFF000000),
    scrim: const Color(0xFF000000),
  );
}

TextTheme _textTheme() {
  return TextTheme(
    headlineLarge: NaghmText.headlineLg,
    headlineMedium: NaghmText.headlineLgMobile,
    headlineSmall: NaghmText.headlineMd,
    titleLarge: NaghmText.titleLg,
    titleMedium: NaghmText.titleMd,
    titleSmall: NaghmText.labelLg,
    bodyLarge: NaghmText.bodyLg,
    bodyMedium: NaghmText.bodyMd,
    bodySmall: NaghmText.labelSm,
    labelLarge: NaghmText.labelLg,
    labelMedium: NaghmText.labelSm,
    labelSmall: NaghmText.monoMd,
  );
}

/// Builds the Naghm theme for the given brightness.
ThemeData naghmTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final scheme = _scheme(brightness);
  final palette = dark ? NaghmPalette.dark() : NaghmPalette.light();

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    textTheme: _textTheme(),
    scaffoldBackgroundColor: scheme.surface,
    splashFactory: NoSplash.splashFactory,
    highlightColor: dark ? Colors.white10 : Colors.black12,
    iconTheme: IconThemeData(color: scheme.onSurface),
    extensions: [palette],
    sliderTheme: SliderThemeData(
      trackHeight: 6,
      activeTrackColor: NaghmColors.violet,
      inactiveTrackColor: palette.progressTrack,
      thumbColor: Colors.white,
      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
      overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
      trackShape: const RoundedRectSliderTrackShape(),
    ),
  );
}
