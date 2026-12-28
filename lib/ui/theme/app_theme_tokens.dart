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

  Color get signal => const Color(0xFF8CD2F4);
  Color get signalPressed => const Color(0xFF2898CE);
  Color get signalGlow => signal.withAlpha(0x40);
  Color get signalSurface => signal.withAlpha(0x1F);
  Color get onSignal =>
      isShortwave ? const Color(0xFF031422) : const Color(0xFF071622);

  Color get onAir => isShortwave ? const Color(0xFF76CAFF) : signal;
  Color get onAirGlow => onAir.withAlpha(0x40);
  Color get onAirSurface => onAir.withAlpha(0x22);

  Color get backgroundDeep =>
      isShortwave ? const Color(0xFF080C11) : const Color(0xFF0A0F14);
  Color get background =>
      isShortwave ? const Color(0xFF0C1015) : const Color(0xFF10161C);
  Color get surface =>
      isShortwave ? const Color(0xFF19232E) : const Color(0xFF1A2631);
  Color get surfaceRaised =>
      isShortwave ? const Color(0xFF203240) : const Color(0xFF223949);
  Color get surfaceOverlay =>
      isShortwave ? const Color(0xFF2F4758) : const Color(0xFF314957);

  Color get textPrimary =>
      isShortwave ? const Color(0xFFF6F9FC) : const Color(0xFFF4F8FA);
  Color get hover => textPrimary.withAlpha(0x14);
  Color get pressed => textPrimary.withAlpha(0x24);
  Color get textSecondary =>
      isShortwave ? const Color(0xFFB3C2CE) : const Color(0xFFB5C3CF);
  Color get textMuted =>
      isShortwave ? const Color(0xFF9EAFBE) : const Color(0xFF98ACBB);

  Color get outline =>
      isShortwave ? const Color(0xFF273440) : const Color(0xFF25323F);
  Color get outlineStrong =>
      isShortwave ? const Color(0xFF3C5062) : const Color(0xFF435968);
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

  static const Curve entranceCurve = Curves.easeOutCubic;
  static const Curve exitCurve = Curves.easeInCubic;
  static const Curve pulseCurve = Curves.easeInOut;
}
