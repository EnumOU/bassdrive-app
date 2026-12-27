import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../models/app_design.dart';

extension DesignContext on BuildContext {
  AppStyle get appStyle =>
      Theme.of(this).extension<AppStyle>() ?? AppStyle.jacket;
}

/// The layout, colors and typography change together at the app's Theme.
@immutable
class AppStyle extends ThemeExtension<AppStyle> {
  const AppStyle(this.design);
  static const jacket = AppStyle(AppDesign.jacket);
  static const shortwave = AppStyle(AppDesign.shortwave);

  final AppDesign design;
  bool get isShortwave => design == AppDesign.shortwave;

  @override
  AppStyle copyWith({AppDesign? design}) => AppStyle(design ?? this.design);

  @override
  AppStyle lerp(AppStyle? other, double t) =>
      other == null || t < .5 ? this : other;

  Color get signal =>
      isShortwave ? const Color(0xFFFFCE48) : const Color(0xFFB5E5D5);
  Color get signalPressed =>
      isShortwave ? const Color(0xFFE6BC2E) : const Color(0xFF99CDBB);
  Color get signalGlow =>
      isShortwave ? const Color(0x40FFCE48) : const Color(0x40B5E5D5);
  Color get signalSurface =>
      isShortwave ? const Color(0x1FFFCE48) : const Color(0x1FB5E5D5);
  Color get onSignal =>
      isShortwave ? const Color(0xFF1A1405) : const Color(0xFF0E231D);

  Color get onAir =>
      isShortwave ? const Color(0xFFFF654E) : const Color(0xFFA4D6C6);
  Color get onAirGlow =>
      isShortwave ? const Color(0x40FF654E) : const Color(0x40A4D6C6);
  Color get onAirSurface =>
      isShortwave ? const Color(0x22FF654E) : const Color(0x22A4D6C6);

  Color get backgroundDeep =>
      isShortwave ? const Color(0xFF121110) : const Color(0xFF0D1514);
  Color get background =>
      isShortwave ? const Color(0xFF151413) : const Color(0xFF101918);
  Color get surface =>
      isShortwave ? const Color(0xFF242321) : const Color(0xFF1B2B28);
  Color get surfaceRaised =>
      isShortwave ? const Color(0xFF302E2B) : const Color(0xFF263B36);
  Color get surfaceOverlay =>
      isShortwave ? const Color(0xFF3D3935) : const Color(0xFF324B46);

  Color get textPrimary =>
      isShortwave ? const Color(0xFFFFF9ED) : const Color(0xFFF0F8F6);
  Color get hover =>
      isShortwave ? const Color(0x14FFF9ED) : const Color(0x14F0F8F6);
  Color get pressed =>
      isShortwave ? const Color(0x24FFF9ED) : const Color(0x24F0F8F6);
  Color get textSecondary =>
      isShortwave ? const Color(0xFFC4BFB7) : const Color(0xFFADBFBA);
  Color get textMuted =>
      isShortwave ? const Color(0xFFA9A49D) : const Color(0xFF98ADA8);

  Color get outline =>
      isShortwave ? const Color(0xFF383532) : const Color(0xFF263330);
  Color get outlineStrong =>
      isShortwave ? const Color(0xFF514D47) : const Color(0xFF405450);
  Color get success => const Color(0xFF8FD9A8);
  Color get error => const Color(0xFFFF7A7A);

  static const List<FontFeature> tabular = [FontFeature.tabularFigures()];

  TextStyle display({
    required double size,
    FontWeight? weight,
    Color? color,
    double? height,
    double? letterSpacing,
  }) {
    if (isShortwave) {
      weight ??= FontWeight.w800;
      return GoogleFonts.bigShoulders(
        fontSize: size,
        fontWeight:
            weight.value < FontWeight.w700.value ? FontWeight.w700 : weight,
        height: height ?? .95,
        letterSpacing: letterSpacing ?? 0,
        color: color ?? textPrimary,
      );
    }
    weight ??= FontWeight.w600;
    return GoogleFonts.instrumentSans(
      fontSize: size,
      fontWeight:
          weight.value > FontWeight.w700.value ? FontWeight.w700 : weight,
      height: height ?? 1.12,
      letterSpacing: letterSpacing ?? -size * .035,
      color: color ?? textPrimary,
    );
  }

  TextStyle kicker({
    double size = 11,
    Color? color,
    double letterSpacing = 1.4,
  }) {
    return GoogleFonts.instrumentSans(
      fontSize: size,
      fontWeight: FontWeight.w700,
      height: 1.2,
      letterSpacing: letterSpacing,
      color: color ?? textMuted,
      fontFeatures: tabular,
    );
  }

  TextStyle _ui(
    double size,
    FontWeight weight,
    Color color, {
    double height = 1.4,
    double letterSpacing = 0,
  }) {
    return GoogleFonts.instrumentSans(
      fontSize: size,
      fontWeight: weight,
      height: height,
      letterSpacing: letterSpacing,
      color: color,
    );
  }

  // Load both designs before laying out text so a switch never measures
  // a heading in a fallback font and then paints it in Big Shoulders.
  static Future<void> loadFonts() async {
    for (final weight in [
      FontWeight.w400,
      FontWeight.w500,
      FontWeight.w600,
      FontWeight.w700
    ]) {
      GoogleFonts.instrumentSans(fontWeight: weight);
    }
    for (final weight in [FontWeight.w700, FontWeight.w800, FontWeight.w900]) {
      GoogleFonts.bigShoulders(fontWeight: weight);
    }
    await GoogleFonts.pendingFonts();
  }

  TextTheme textTheme(ColorScheme colorScheme) {
    final onSurface = colorScheme.onSurface;

    return TextTheme(
      displayLarge:
          display(size: 56, weight: FontWeight.w900, color: onSurface),
      displayMedium:
          display(size: 40, weight: FontWeight.w800, color: onSurface),
      displaySmall: display(
        size: 32,
        weight: isShortwave ? FontWeight.w800 : FontWeight.w600,
        color: onSurface,
      ),
      headlineMedium:
          display(size: 28, weight: FontWeight.w700, color: onSurface),
      headlineSmall:
          display(size: 24, weight: FontWeight.w700, color: onSurface),
      titleLarge: _ui(17, FontWeight.w600, onSurface, height: 1.3),
      titleMedium: _ui(15, FontWeight.w600, onSurface, height: 1.3),
      titleSmall: _ui(13, FontWeight.w600, onSurface, height: 1.3),
      bodyLarge: _ui(16, FontWeight.w400, onSurface, height: 1.45),
      bodyMedium: _ui(14, FontWeight.w400, textSecondary, height: 1.4),
      bodySmall: _ui(12.5, FontWeight.w400, textMuted, height: 1.35),
      labelLarge: _ui(15, FontWeight.w600, onSurface, height: 1.2),
      labelMedium: _ui(13, FontWeight.w500, textSecondary, height: 1.2)
          .copyWith(fontFeatures: tabular),
      labelSmall: _ui(11.5, FontWeight.w500, textMuted, height: 1.2)
          .copyWith(fontFeatures: tabular),
    );
  }
}

class AppSpacing {
  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
  static const double xxl = 40;
}

/// Radii follow hierarchy: small tiles are nearly square, sheets are softer,
/// and only the transport buttons are fully round.
class AppRadii {
  static const double xs = 2;
  static const double sm = 6;
  static const double control = 8;
  static const double md = 10;
  static const double lg = 16;
  static const double xl = 22;
  static const double pill = 999;
}

class AppElevation {
  static const double card = 0;
  static const double floating = 0;
  static const double focused = 6;
}

class AppMotion {
  static const Duration quick = Duration(milliseconds: 140);
  static const Duration regular = Duration(milliseconds: 260);
  static const Duration emphasis = Duration(milliseconds: 420);

  /// One beat at 174 BPM, the drum & bass reference tempo.
  static const Duration beat = Duration(microseconds: 344828);

  static const Curve entranceCurve = Curves.easeOutCubic;
  static const Curve exitCurve = Curves.easeInCubic;
  static const Curve pulseCurve = Curves.easeInOut;
}
