import 'dart:math' as math;
import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:flutter/foundation.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter_animate/flutter_animate.dart';

import 'services.dart';
part 'flip_clock.dart';
part 'components.dart';
part 'sheets.dart';
part 'permissions.dart';

abstract final class Motion {
  static const curve = Cubic(.22, 1, .36, 1);
  static const settle = Cubic(.34, 1.36, .64, 1);
  static Duration duration(BuildContext c, [int ms = 250]) =>
      MediaQuery.disableAnimationsOf(c)
      ? Duration.zero
      : Duration(milliseconds: ms);
}

enum UiStyle {
  obsidian('obsidian', 'Obsidian', 'Precision dark & emerald'),
  cupertino('cupertino', 'Cupertino', 'Layered glass & system blue'),
  atelier('atelier', 'Atelier', 'Warm paper & terracotta'),
  liquidGlass('liquid_glass', 'Liquid Glass', 'Refractive translucent depth');

  final String id;
  final String label;
  final String tagline;
  const UiStyle(this.id, this.label, this.tagline);

  static UiStyle parse(String? raw) => switch (raw?.trim().toLowerCase()) {
    'cupertino' => UiStyle.cupertino,
    'atelier' => UiStyle.atelier,
    'liquid_glass' || 'liquidglass' => UiStyle.liquidGlass,
    _ => UiStyle.obsidian,
  };
}

enum UiDensity {
  comfortable('comfortable', 'Comfortable'),
  compact('compact', 'Compact');

  final String id;
  final String label;
  const UiDensity(this.id, this.label);

  static UiDensity parse(String? raw) => switch (raw?.trim().toLowerCase()) {
    'compact' => UiDensity.compact,
    _ => UiDensity.comfortable,
  };
}

@immutable
class AppStyleTokens extends ThemeExtension<AppStyleTokens> {
  final UiStyle style;
  final UiDensity density;
  final bool glassSurfaces;
  final double pageGap;
  final double cardPadding;
  final double sheetPadding;
  final double controlHeight;
  final double cardRadius;
  final double controlRadius;
  final double buttonRadius;
  final double sheetRadius;
  final double navRadius;
  final double tileRadius;
  final double borderWidth;
  final double glassBlur;
  final double glassThickness;
  final double glassLightAlpha;
  final double glassDarkAlpha;
  final bool flatSurfaces;
  final List<BoxShadow>? cardShadows;
  final Color heroStart;
  final Color heroEnd;
  final Color heroForeground;
  final Color heroMuted;
  final Color heroBorder;
  final Color heroAccent;
  final Color positiveColor;
  final Color savingsColor;
  final List<Color> chartPalette;
  final double titleTracking;
  final bool pillNavIndicator;

  bool get isCompact => density == UiDensity.compact;

  const AppStyleTokens({
    required this.style,
    this.density = UiDensity.comfortable,
    this.glassSurfaces = false,
    this.pageGap = 16,
    this.cardPadding = 20,
    this.sheetPadding = 18,
    this.controlHeight = 48,
    required this.cardRadius,
    required this.controlRadius,
    required this.buttonRadius,
    required this.sheetRadius,
    required this.navRadius,
    required this.tileRadius,
    required this.borderWidth,
    required this.glassBlur,
    required this.glassThickness,
    required this.glassLightAlpha,
    required this.glassDarkAlpha,
    required this.flatSurfaces,
    required this.cardShadows,
    required this.heroStart,
    required this.heroEnd,
    required this.heroForeground,
    required this.heroMuted,
    required this.heroBorder,
    required this.heroAccent,
    required this.positiveColor,
    required this.savingsColor,
    required this.chartPalette,
    required this.titleTracking,
    required this.pillNavIndicator,
  });

  static AppStyleTokens forStyle(
    UiStyle style, {
    required bool dark,
    UiDensity density = UiDensity.comfortable,
  }) {
    final compact = density == UiDensity.compact;
    final pageGap = compact ? 10.0 : 16.0;
    final cardPadding = compact ? 13.0 : 20.0;
    final sheetPadding = compact ? 14.0 : 18.0;
    final controlHeight = compact ? 42.0 : 48.0;
    return switch (style) {
      UiStyle.obsidian => AppStyleTokens(
        style: UiStyle.obsidian,
        density: density,
        pageGap: pageGap,
        cardPadding: cardPadding,
        sheetPadding: sheetPadding,
        controlHeight: controlHeight,
        cardRadius: 18,
        controlRadius: 12,
        buttonRadius: 12,
        sheetRadius: 24,
        navRadius: 28,
        tileRadius: 8,
        borderWidth: 1.0,
        glassBlur: 18,
        glassThickness: 18,
        glassLightAlpha: 0.82,
        glassDarkAlpha: 0.78,
        flatSurfaces: false,
        cardShadows: dark
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: .04),
                  blurRadius: 14,
                  offset: const Offset(0, 4),
                ),
              ],
        heroStart: dark ? const Color(0xff13171e) : const Color(0xff0b0d10),
        heroEnd: dark ? const Color(0xff0d0f12) : const Color(0xff161b23),
        heroForeground: const Color(0xfff8fafc),
        heroMuted: Colors.white.withValues(alpha: .72),
        heroBorder: dark
            ? const Color(0xff232832)
            : Colors.white.withValues(alpha: .08),
        heroAccent: const Color(0xff10b981),
        positiveColor: dark ? const Color(0xff10b981) : const Color(0xff059669),
        savingsColor: dark ? const Color(0xff60a5fa) : const Color(0xff2563eb),
        chartPalette: const [
          Color(0xff10b981),
          Color(0xff3b82f6),
          Color(0xfff59e0b),
          Color(0xff8b5cf6),
          Color(0xfff43f5e),
          Color(0xff64748b),
        ],
        titleTracking: 0.4,
        pillNavIndicator: false,
      ),
      UiStyle.cupertino => AppStyleTokens(
        style: UiStyle.cupertino,
        density: density,
        glassSurfaces: true,
        pageGap: pageGap,
        cardPadding: cardPadding,
        sheetPadding: sheetPadding,
        controlHeight: controlHeight,
        cardRadius: 22,
        controlRadius: 14,
        buttonRadius: 14,
        sheetRadius: 28,
        navRadius: 30,
        tileRadius: 12,
        borderWidth: 0.65,
        glassBlur: 24,
        glassThickness: 22,
        glassLightAlpha: 0.74,
        glassDarkAlpha: 0.68,
        flatSurfaces: false,
        cardShadows: dark
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: .06),
                  blurRadius: 20,
                  offset: const Offset(0, 6),
                ),
                BoxShadow(
                  color: Colors.black.withValues(alpha: .03),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
        heroStart: dark ? const Color(0xff1c1c1e) : const Color(0xff182235),
        heroEnd: dark ? const Color(0xff141923) : const Color(0xff0f172a),
        heroForeground: const Color(0xfff5f5f7),
        heroMuted: Colors.white.withValues(alpha: .72),
        heroBorder: Colors.white.withValues(alpha: .12),
        heroAccent: const Color(0xff30d158),
        positiveColor: dark ? const Color(0xff30d158) : const Color(0xff248a3d),
        savingsColor: dark ? const Color(0xff5e5ce6) : const Color(0xff5856d6),
        chartPalette: dark
            ? const [
                Color(0xff0a84ff),
                Color(0xff30d158),
                Color(0xffff9f0a),
                Color(0xffbf5af2),
                Color(0xffff453a),
                Color(0xff64d2ff),
              ]
            : const [
                Color(0xff007aff),
                Color(0xff34c759),
                Color(0xffff9500),
                Color(0xffaf52de),
                Color(0xffff3b30),
                Color(0xff5ac8fa),
              ],
        titleTracking: -0.4,
        pillNavIndicator: true,
      ),
      UiStyle.atelier => AppStyleTokens(
        style: UiStyle.atelier,
        density: density,
        pageGap: pageGap,
        cardPadding: cardPadding,
        sheetPadding: sheetPadding,
        controlHeight: controlHeight,
        cardRadius: 12,
        controlRadius: 8,
        buttonRadius: 12,
        sheetRadius: 16,
        navRadius: 16,
        tileRadius: 4,
        borderWidth: 1.0,
        glassBlur: 12,
        glassThickness: 10,
        glassLightAlpha: 0.92,
        glassDarkAlpha: 0.90,
        flatSurfaces: true,
        cardShadows: null,
        heroStart: dark ? const Color(0xff211d19) : const Color(0xff1e1a17),
        heroEnd: dark ? const Color(0xff171411) : const Color(0xff2b2520),
        heroForeground: const Color(0xfff7f3ec),
        heroMuted: const Color(0xfff7f3ec).withValues(alpha: .72),
        heroBorder: const Color(0xff332e29),
        heroAccent: const Color(0xffe67e51),
        positiveColor: dark ? const Color(0xff52b788) : const Color(0xff2b6a4a),
        savingsColor: dark ? const Color(0xff7ea8be) : const Color(0xff35637a),
        chartPalette: dark
            ? const [
                Color(0xffe67e51),
                Color(0xff52b788),
                Color(0xffd9a05b),
                Color(0xff7ea8be),
                Color(0xffc96a6b),
                Color(0xff8c8275),
              ]
            : const [
                Color(0xffb84a27),
                Color(0xff2b6a4a),
                Color(0xffb7791f),
                Color(0xff35637a),
                Color(0xff9b2c2c),
                Color(0xff6b6359),
              ],
        titleTracking: 1.4,
        pillNavIndicator: false,
      ),
      UiStyle.liquidGlass => AppStyleTokens(
        style: UiStyle.liquidGlass,
        density: density,
        glassSurfaces: true,
        pageGap: pageGap,
        cardPadding: cardPadding,
        sheetPadding: sheetPadding,
        controlHeight: controlHeight,
        cardRadius: 24,
        controlRadius: 15,
        buttonRadius: 16,
        sheetRadius: 30,
        navRadius: 32,
        tileRadius: 11,
        borderWidth: 0.85,
        glassBlur: 26,
        glassThickness: 24,
        glassLightAlpha: 0.64,
        glassDarkAlpha: 0.54,
        flatSurfaces: false,
        cardShadows: dark
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: .32),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ]
            : [
                BoxShadow(
                  color: const Color(0xff0f172a).withValues(alpha: .08),
                  blurRadius: 22,
                  offset: const Offset(0, 8),
                ),
                BoxShadow(
                  color: Colors.white.withValues(alpha: .55),
                  blurRadius: 4,
                  offset: const Offset(0, -1),
                ),
              ],
        heroStart: dark ? const Color(0xff0f1d33) : const Color(0xff0e243d),
        heroEnd: dark ? const Color(0xff091120) : const Color(0xff163659),
        heroForeground: const Color(0xfff0f9ff),
        heroMuted: Colors.white.withValues(alpha: .74),
        heroBorder: Colors.white.withValues(alpha: dark ? .18 : .22),
        heroAccent: dark ? const Color(0xff38bdf8) : const Color(0xff0ea5e9),
        positiveColor: dark ? const Color(0xff34d399) : const Color(0xff059669),
        savingsColor: dark ? const Color(0xff818cf8) : const Color(0xff4f46e5),
        chartPalette: dark
            ? const [
                Color(0xff38bdf8),
                Color(0xff34d399),
                Color(0xff818cf8),
                Color(0xfffbbf24),
                Color(0xfffb7185),
                Color(0xff94a3b8),
              ]
            : const [
                Color(0xff0284c7),
                Color(0xff059669),
                Color(0xff4f46e5),
                Color(0xffd97706),
                Color(0xffe11d48),
                Color(0xff475569),
              ],
        titleTracking: -0.2,
        pillNavIndicator: true,
      ),
    };
  }

  static double _lerpDouble(double a, double b, double t) => a + (b - a) * t;

  @override
  AppStyleTokens copyWith({
    UiStyle? style,
    UiDensity? density,
    bool? glassSurfaces,
    double? pageGap,
    double? cardPadding,
    double? sheetPadding,
    double? controlHeight,
    double? cardRadius,
    double? controlRadius,
    double? buttonRadius,
    double? sheetRadius,
    double? navRadius,
    double? tileRadius,
    double? borderWidth,
    double? glassBlur,
    double? glassThickness,
    double? glassLightAlpha,
    double? glassDarkAlpha,
    bool? flatSurfaces,
    List<BoxShadow>? cardShadows,
    bool clearCardShadows = false,
    Color? heroStart,
    Color? heroEnd,
    Color? heroForeground,
    Color? heroMuted,
    Color? heroBorder,
    Color? heroAccent,
    Color? positiveColor,
    Color? savingsColor,
    List<Color>? chartPalette,
    double? titleTracking,
    bool? pillNavIndicator,
  }) => AppStyleTokens(
    style: style ?? this.style,
    density: density ?? this.density,
    glassSurfaces: glassSurfaces ?? this.glassSurfaces,
    pageGap: pageGap ?? this.pageGap,
    cardPadding: cardPadding ?? this.cardPadding,
    sheetPadding: sheetPadding ?? this.sheetPadding,
    controlHeight: controlHeight ?? this.controlHeight,
    cardRadius: cardRadius ?? this.cardRadius,
    controlRadius: controlRadius ?? this.controlRadius,
    buttonRadius: buttonRadius ?? this.buttonRadius,
    sheetRadius: sheetRadius ?? this.sheetRadius,
    navRadius: navRadius ?? this.navRadius,
    tileRadius: tileRadius ?? this.tileRadius,
    borderWidth: borderWidth ?? this.borderWidth,
    glassBlur: glassBlur ?? this.glassBlur,
    glassThickness: glassThickness ?? this.glassThickness,
    glassLightAlpha: glassLightAlpha ?? this.glassLightAlpha,
    glassDarkAlpha: glassDarkAlpha ?? this.glassDarkAlpha,
    flatSurfaces: flatSurfaces ?? this.flatSurfaces,
    cardShadows: clearCardShadows ? null : (cardShadows ?? this.cardShadows),
    heroStart: heroStart ?? this.heroStart,
    heroEnd: heroEnd ?? this.heroEnd,
    heroForeground: heroForeground ?? this.heroForeground,
    heroMuted: heroMuted ?? this.heroMuted,
    heroBorder: heroBorder ?? this.heroBorder,
    heroAccent: heroAccent ?? this.heroAccent,
    positiveColor: positiveColor ?? this.positiveColor,
    savingsColor: savingsColor ?? this.savingsColor,
    chartPalette: chartPalette ?? this.chartPalette,
    titleTracking: titleTracking ?? this.titleTracking,
    pillNavIndicator: pillNavIndicator ?? this.pillNavIndicator,
  );

  @override
  AppStyleTokens lerp(ThemeExtension<AppStyleTokens>? other, double t) {
    if (other is! AppStyleTokens) return this;
    final palette = chartPalette.length == other.chartPalette.length
        ? [
            for (var i = 0; i < chartPalette.length; i++)
              Color.lerp(chartPalette[i], other.chartPalette[i], t) ??
                  chartPalette[i],
          ]
        : (t < 0.5 ? chartPalette : other.chartPalette);
    return AppStyleTokens(
      style: t < 0.5 ? style : other.style,
      density: t < 0.5 ? density : other.density,
      glassSurfaces: t < 0.5 ? glassSurfaces : other.glassSurfaces,
      pageGap: _lerpDouble(pageGap, other.pageGap, t),
      cardPadding: _lerpDouble(cardPadding, other.cardPadding, t),
      sheetPadding: _lerpDouble(sheetPadding, other.sheetPadding, t),
      controlHeight: _lerpDouble(controlHeight, other.controlHeight, t),
      cardRadius: _lerpDouble(cardRadius, other.cardRadius, t),
      controlRadius: _lerpDouble(controlRadius, other.controlRadius, t),
      buttonRadius: _lerpDouble(buttonRadius, other.buttonRadius, t),
      sheetRadius: _lerpDouble(sheetRadius, other.sheetRadius, t),
      navRadius: _lerpDouble(navRadius, other.navRadius, t),
      tileRadius: _lerpDouble(tileRadius, other.tileRadius, t),
      borderWidth: _lerpDouble(borderWidth, other.borderWidth, t),
      glassBlur: _lerpDouble(glassBlur, other.glassBlur, t),
      glassThickness: _lerpDouble(glassThickness, other.glassThickness, t),
      glassLightAlpha: _lerpDouble(glassLightAlpha, other.glassLightAlpha, t),
      glassDarkAlpha: _lerpDouble(glassDarkAlpha, other.glassDarkAlpha, t),
      flatSurfaces: t < 0.5 ? flatSurfaces : other.flatSurfaces,
      cardShadows: BoxShadow.lerpList(cardShadows, other.cardShadows, t),
      heroStart: Color.lerp(heroStart, other.heroStart, t) ?? heroStart,
      heroEnd: Color.lerp(heroEnd, other.heroEnd, t) ?? heroEnd,
      heroForeground:
          Color.lerp(heroForeground, other.heroForeground, t) ?? heroForeground,
      heroMuted: Color.lerp(heroMuted, other.heroMuted, t) ?? heroMuted,
      heroBorder: Color.lerp(heroBorder, other.heroBorder, t) ?? heroBorder,
      heroAccent: Color.lerp(heroAccent, other.heroAccent, t) ?? heroAccent,
      positiveColor:
          Color.lerp(positiveColor, other.positiveColor, t) ?? positiveColor,
      savingsColor:
          Color.lerp(savingsColor, other.savingsColor, t) ?? savingsColor,
      chartPalette: palette,
      titleTracking: _lerpDouble(titleTracking, other.titleTracking, t),
      pillNavIndicator: t < 0.5 ? pillNavIndicator : other.pillNavIndicator,
    );
  }
}

abstract final class Design {
  static const radius = 18.0;
  static const space = 24.0;
  static const chart = [
    Color(0xff10b981),
    Color(0xff3b82f6),
    Color(0xfff59e0b),
    Color(0xff8b5cf6),
    Color(0xfff43f5e),
    Color(0xff64748b),
  ];

  static AppStyleTokens styleOf(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<AppStyleTokens>() ??
        AppStyleTokens.forStyle(
          UiStyle.obsidian,
          dark: theme.brightness == Brightness.dark,
        );
  }

  static List<Color> chartOf(BuildContext context) =>
      styleOf(context).chartPalette;

  static ({Color canvas, ColorScheme scheme}) _paletteFor(
    UiStyle style,
    bool dark,
  ) {
    switch (style) {
      case UiStyle.obsidian:
        final foreground = dark
            ? const Color(0xfff8fafc)
            : const Color(0xff0b0d10);
        final surface = dark
            ? const Color(0xff0d0f12)
            : const Color(0xffffffff);
        final canvas = dark ? const Color(0xff000000) : const Color(0xfff6f7f9);
        final primary = dark
            ? const Color(0xff10b981)
            : const Color(0xff059669);
        return (
          canvas: canvas,
          scheme:
              ColorScheme.fromSeed(
                seedColor: primary,
                brightness: dark ? Brightness.dark : Brightness.light,
              ).copyWith(
                primary: primary,
                onPrimary: dark
                    ? const Color(0xff04150e)
                    : const Color(0xffffffff),
                primaryContainer: dark
                    ? const Color(0xff0b291e)
                    : const Color(0xffecfdf5),
                onPrimaryContainer: dark
                    ? const Color(0xff6ee7b7)
                    : const Color(0xff065f46),
                surface: surface,
                onSurface: foreground,
                onSurfaceVariant: dark
                    ? const Color(0xff8e97a4)
                    : const Color(0xff5c6573),
                surfaceContainerLow: dark
                    ? const Color(0xff14171c)
                    : const Color(0xfff2f4f7),
                surfaceContainer: dark
                    ? const Color(0xff1a1e25)
                    : const Color(0xffeaedf2),
                surfaceContainerHigh: dark
                    ? const Color(0xff222730)
                    : const Color(0xffe2e6ed),
                surfaceContainerHighest: dark
                    ? const Color(0xff2a303b)
                    : const Color(0xffd8dee7),
                outline: dark
                    ? const Color(0xff525a69)
                    : const Color(0xff717a88),
                outlineVariant: dark
                    ? const Color(0xff232832)
                    : const Color(0xffe2e6ed),
                error: dark ? const Color(0xfff87171) : const Color(0xffdc2626),
                onError: dark
                    ? const Color(0xff2b0707)
                    : const Color(0xffffffff),
              ),
        );
      case UiStyle.cupertino:
        final foreground = dark
            ? const Color(0xfff5f5f7)
            : const Color(0xff000000);
        final surface = dark
            ? const Color(0xff1c1c1e)
            : const Color(0xffffffff);
        final canvas = dark ? const Color(0xff000000) : const Color(0xfff2f2f7);
        final primary = dark
            ? const Color(0xff0a84ff)
            : const Color(0xff007aff);
        return (
          canvas: canvas,
          scheme:
              ColorScheme.fromSeed(
                seedColor: primary,
                brightness: dark ? Brightness.dark : Brightness.light,
              ).copyWith(
                primary: primary,
                onPrimary: const Color(0xffffffff),
                primaryContainer: dark
                    ? const Color(0xff0b2545)
                    : const Color(0xffe5f1ff),
                onPrimaryContainer: dark
                    ? const Color(0xff64b5ff)
                    : const Color(0xff004c99),
                surface: surface,
                onSurface: foreground,
                onSurfaceVariant: dark
                    ? const Color(0xff98989d)
                    : const Color(0xff6c6c70),
                surfaceContainerLow: dark
                    ? const Color(0xff2c2c2e)
                    : const Color(0xffe5e5ea),
                surfaceContainer: dark
                    ? const Color(0xff3a3a3c)
                    : const Color(0xffdcdce1),
                surfaceContainerHigh: dark
                    ? const Color(0xff48484a)
                    : const Color(0xffd1d1d6),
                surfaceContainerHighest: dark
                    ? const Color(0xff636366)
                    : const Color(0xffc7c7cc),
                outline: dark
                    ? const Color(0xff636366)
                    : const Color(0xff8e8e93),
                outlineVariant: dark
                    ? const Color(0xff38383a)
                    : const Color(0xffd1d1d6),
                error: dark ? const Color(0xffff453a) : const Color(0xffff3b30),
                onError: const Color(0xffffffff),
              ),
        );
      case UiStyle.atelier:
        final foreground = dark
            ? const Color(0xfff5f1ea)
            : const Color(0xff1f1b16);
        final surface = dark
            ? const Color(0xff1b1917)
            : const Color(0xfffffdf9);
        final canvas = dark ? const Color(0xff11100e) : const Color(0xfff6f3ec);
        final primary = dark
            ? const Color(0xffe67e51)
            : const Color(0xffb84a27);
        return (
          canvas: canvas,
          scheme:
              ColorScheme.fromSeed(
                seedColor: primary,
                brightness: dark ? Brightness.dark : Brightness.light,
              ).copyWith(
                primary: primary,
                onPrimary: dark
                    ? const Color(0xff1e0f08)
                    : const Color(0xffffffff),
                primaryContainer: dark
                    ? const Color(0xff331e15)
                    : const Color(0xfffbeae3),
                onPrimaryContainer: dark
                    ? const Color(0xfff8b696)
                    : const Color(0xff7a2e16),
                surface: surface,
                onSurface: foreground,
                onSurfaceVariant: dark
                    ? const Color(0xffa89f92)
                    : const Color(0xff665e52),
                surfaceContainerLow: dark
                    ? const Color(0xff24211e)
                    : const Color(0xffefeae0),
                surfaceContainer: dark
                    ? const Color(0xff2c2824)
                    : const Color(0xffe7e0d3),
                surfaceContainerHigh: dark
                    ? const Color(0xff332e29)
                    : const Color(0xffdfd8ca),
                surfaceContainerHighest: dark
                    ? const Color(0xff3f3933)
                    : const Color(0xffd4cbba),
                outline: dark
                    ? const Color(0xff6e655b)
                    : const Color(0xff7e7568),
                outlineVariant: dark
                    ? const Color(0xff332e29)
                    : const Color(0xffdfd8ca),
                error: dark ? const Color(0xffe05a5a) : const Color(0xffc53030),
                onError: dark
                    ? const Color(0xff280909)
                    : const Color(0xffffffff),
              ),
        );
      case UiStyle.liquidGlass:
        final foreground = dark
            ? const Color(0xfff0f9ff)
            : const Color(0xff0f172a);
        final surface = dark
            ? const Color(0xff101a2c)
            : const Color(0xffffffff);
        final canvas = dark ? const Color(0xff050914) : const Color(0xffeaf0f8);
        final primary = dark
            ? const Color(0xff38bdf8)
            : const Color(0xff0284c7);
        return (
          canvas: canvas,
          scheme:
              ColorScheme.fromSeed(
                seedColor: primary,
                brightness: dark ? Brightness.dark : Brightness.light,
              ).copyWith(
                primary: primary,
                onPrimary: dark
                    ? const Color(0xff031926)
                    : const Color(0xffffffff),
                primaryContainer: dark
                    ? const Color(0xff0c2a42)
                    : const Color(0xffe0f2fe),
                onPrimaryContainer: dark
                    ? const Color(0xff7dd3fc)
                    : const Color(0xff075985),
                surface: surface,
                onSurface: foreground,
                onSurfaceVariant: dark
                    ? const Color(0xff94a3b8)
                    : const Color(0xff475569),
                surfaceContainerLow: dark
                    ? const Color(0xff16243b)
                    : const Color(0xffe2eaf4),
                surfaceContainer: dark
                    ? const Color(0xff1c2d48)
                    : const Color(0xffd7e2f0),
                surfaceContainerHigh: dark
                    ? const Color(0xff233655)
                    : const Color(0xffcbd8e8),
                surfaceContainerHighest: dark
                    ? const Color(0xff2d4368)
                    : const Color(0xffbdcce0),
                outline: dark
                    ? const Color(0xff476285)
                    : const Color(0xff64748b),
                outlineVariant: dark
                    ? const Color(0xff23344d)
                    : const Color(0xffcbd8e8),
                error: dark ? const Color(0xfffb7185) : const Color(0xffe11d48),
                onError: dark
                    ? const Color(0xff2a0610)
                    : const Color(0xffffffff),
              ),
        );
    }
  }

  static ThemeData theme(
    bool dark, {
    UiStyle style = UiStyle.obsidian,
    UiDensity density = UiDensity.comfortable,
  }) {
    final tokens = AppStyleTokens.forStyle(style, dark: dark, density: density);
    final compact = tokens.isCompact;
    final palette = _paletteFor(style, dark);
    final scheme = palette.scheme;
    final surface = scheme.surface;
    final foreground = scheme.onSurface;
    final chipRadius = (tokens.controlRadius - 2).clamp(4.0, 20.0).toDouble();
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      extensions: [tokens],
      fontFamily: 'Geist',
      scaffoldBackgroundColor: palette.canvas,
      textTheme: TextTheme(
        displayLarge: TextStyle(
          fontSize: 56,
          fontWeight: FontWeight.w600,
          letterSpacing: -2.5,
          color: foreground,
        ),
        headlineLarge: TextStyle(
          fontSize: 32,
          fontWeight: FontWeight.w600,
          letterSpacing: -1.1,
          color: foreground,
        ),
        titleLarge: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          letterSpacing: style == UiStyle.cupertino ? -.55 : -.5,
          color: foreground,
        ),
        bodyLarge: TextStyle(fontSize: 16, height: 1.5, color: foreground),
        bodyMedium: TextStyle(
          fontSize: 14,
          height: 1.45,
          letterSpacing: style == UiStyle.cupertino ? 0 : null,
          color: foreground,
        ),
        titleMedium: TextStyle(
          fontSize: 16,
          height: 1.35,
          fontWeight: FontWeight.w600,
          letterSpacing: style == UiStyle.cupertino ? -.3 : null,
          color: foreground,
        ),
        labelLarge: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          letterSpacing: style == UiStyle.cupertino ? -.1 : null,
          color: foreground,
        ),
        labelSmall: style == UiStyle.cupertino
            ? TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: .2,
                color: scheme.onSurfaceVariant,
              )
            : null,
      ),
      iconTheme: IconThemeData(size: 20, color: scheme.onSurfaceVariant),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(minimumSize: const Size(48, 48)),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? scheme.onSurface.withValues(alpha: .3)
              : states.contains(WidgetState.selected)
              ? scheme.onPrimary
              : scheme.onSurfaceVariant,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? scheme.primary
              : scheme.surfaceContainerHighest,
        ),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
        thumbIcon: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? Icon(Icons.check, size: 14, color: scheme.primary)
              : null,
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        side: BorderSide(color: scheme.outlineVariant, width: 1.5),
        fillColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? scheme.primary
              : Colors.transparent,
        ),
        checkColor: WidgetStatePropertyAll(scheme.onPrimary),
      ),
      sliderTheme: SliderThemeData(
        trackHeight: 3,
        activeTrackColor: scheme.primary,
        inactiveTrackColor: scheme.surfaceContainerHighest,
        thumbColor: scheme.primary,
        overlayColor: scheme.primary.withValues(alpha: .1),
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 18),
        valueIndicatorColor: scheme.primary,
        valueIndicatorTextStyle: TextStyle(
          fontFamily: 'Geist Mono',
          fontSize: 12,
          color: scheme.onPrimary,
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: surface,
        foregroundColor: foreground,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      listTileTheme: ListTileThemeData(
        iconColor: scheme.onSurfaceVariant,
        minVerticalPadding: compact ? 6 : 12,
        titleTextStyle: TextStyle(
          fontFamily: 'Geist',
          fontSize: compact ? 14 : 15,
          fontWeight: FontWeight.w600,
          color: foreground,
        ),
        subtitleTextStyle: TextStyle(
          fontFamily: 'Geist',
          fontSize: compact ? 12 : 13,
          height: 1.35,
          color: scheme.onSurfaceVariant,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: Size(48, compact ? 42 : 48),
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 12 : 16,
            vertical: compact ? 8 : 12,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerLow,
        contentPadding: EdgeInsets.symmetric(
          horizontal: compact ? 12 : 14,
          vertical: compact ? 10 : 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(tokens.controlRadius),
          borderSide: BorderSide(
            color: scheme.outlineVariant,
            width: tokens.borderWidth,
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(tokens.controlRadius),
          borderSide: BorderSide(
            color: scheme.outlineVariant,
            width: tokens.borderWidth,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(tokens.controlRadius),
          borderSide: BorderSide(color: scheme.primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(tokens.controlRadius),
          borderSide: BorderSide(
            color: scheme.error,
            width: tokens.borderWidth,
          ),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(tokens.controlRadius),
          borderSide: BorderSide(color: scheme.error, width: 1.5),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: Size(48, compact ? 42 : 50),
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 16 : 20,
            vertical: compact ? 10 : 14,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(tokens.buttonRadius),
          ),
          textStyle: TextStyle(
            fontFamily: 'Geist',
            fontSize: compact ? 13.5 : 14.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: Size(48, compact ? 42 : 48),
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 14 : 18,
            vertical: compact ? 10 : 13,
          ),
          side: BorderSide(
            color: scheme.outlineVariant,
            width: tokens.borderWidth,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(tokens.buttonRadius),
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: scheme.surfaceContainerLow,
        selectedColor: scheme.primaryContainer,
        checkmarkColor: scheme.onPrimaryContainer,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(chipRadius),
        ),
        side: BorderSide(
          color: scheme.outlineVariant.withValues(alpha: .7),
          width: tokens.borderWidth,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        elevation: FloatingDepth.elevation,
        shadowColor: Colors.black.withValues(alpha: dark ? .48 : .28),
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
        titleTextStyle: TextStyle(
          fontFamily: 'Geist',
          fontSize: 20,
          fontWeight: FontWeight.w600,
          letterSpacing: -.5,
          color: foreground,
        ),
        contentTextStyle: TextStyle(
          fontFamily: 'Geist',
          fontSize: 14,
          height: 1.5,
          color: scheme.onSurfaceVariant,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(tokens.cardRadius + 2),
          side: BorderSide(
            color: scheme.outlineVariant,
            width: tokens.borderWidth,
          ),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        dragHandleColor: scheme.onSurface.withValues(alpha: .22),
        dragHandleSize: const Size(36, 4),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(tokens.sheetRadius),
          ),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant,
        thickness: tokens.borderWidth,
        space: 24,
      ),
    );
  }
}

class CanvasBackground extends StatelessWidget {
  const CanvasBackground({super.key});
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = Design.styleOf(context);
    final dark = theme.brightness == Brightness.dark;
    if (!tokens.glassSurfaces || MediaQuery.highContrastOf(context)) {
      return ColoredBox(color: theme.scaffoldBackgroundColor);
    }
    return DecoratedBox(
      decoration: BoxDecoration(color: theme.scaffoldBackgroundColor),
      child: Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(-0.75, -0.82),
                radius: 1.05,
                colors: [
                  (dark ? const Color(0xff0ea5e9) : const Color(0xff38bdf8))
                      .withValues(alpha: dark ? 0.24 : 0.22),
                  Colors.transparent,
                ],
              ),
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(0.85, 0.05),
                radius: 0.95,
                colors: [
                  (dark ? const Color(0xff6366f1) : const Color(0xff818cf8))
                      .withValues(alpha: dark ? 0.20 : 0.16),
                  Colors.transparent,
                ],
              ),
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(-0.4, 0.92),
                radius: 1.0,
                colors: [
                  (dark ? const Color(0xff10b981) : const Color(0xff34d399))
                      .withValues(alpha: dark ? 0.14 : 0.14),
                  Colors.transparent,
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class Entrance extends StatelessWidget {
  final Widget child;
  final int index;
  const Entrance({super.key, required this.child, this.index = 0});
  @override
  Widget build(BuildContext c) {
    if (MediaQuery.disableAnimationsOf(c) || index > 5) {
      return child;
    }
    return child
        .animate(delay: Duration(milliseconds: math.min(index, 6) * 40))
        .fadeIn(duration: Motion.duration(c, 400), curve: Motion.curve)
        .slideY(
          begin: .025,
          end: 0,
          duration: Motion.duration(c, 400),
          curve: Motion.settle,
        );
  }
}

class SizeTransitionPanel extends StatelessWidget {
  final Widget child;
  final AlignmentGeometry alignment;
  const SizeTransitionPanel({
    super.key,
    required this.child,
    this.alignment = Alignment.center,
  });
  @override
  Widget build(BuildContext c) => MediaQuery.disableAnimationsOf(c)
      ? child
      : AnimatedSize(
          duration: const Duration(milliseconds: 250),
          curve: Motion.curve,
          alignment: alignment,
          child: child,
        );
}

class PageBody extends StatelessWidget {
  final String? title, subtitle;
  final List<Widget> children;
  final Widget? action;
  final bool compactHeader;
  final ScrollController? scrollController;
  final Widget? leading;
  const PageBody({
    super.key,
    this.title,
    this.subtitle,
    required this.children,
    this.action,
    this.compactHeader = false,
    this.scrollController,
    this.leading,
  });
  @override
  Widget build(BuildContext c) => WidthLayoutBuilder(
    builder: (c, width) {
      final tokens = Design.styleOf(c);
      final compact = tokens.isCompact;
      final inset = compact ? 14.0 : (width < 380 ? 16.0 : 24.0);
      final horizontal = math.max(inset, (width - 720) / 2);
      final hasHeader =
          (title?.isNotEmpty ?? false) || (subtitle?.isNotEmpty ?? false);
      final header = hasHeader
          ? Entrance(
              child: compactHeader
                  ? Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 56),
                      child: Column(
                        children: [
                          PageTitle(title ?? ""),
                          const SizedBox(height: 4),
                          Text(
                            subtitle ?? "",
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 11,
                              color: Theme.of(c).colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(right: 56),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  subtitle ?? "",
                                  style: TextStyle(
                                    fontSize: 12,
                                    height: 1.4,
                                    fontWeight: FontWeight.w500,
                                    color: Theme.of(c)
                                        .colorScheme
                                        .onSurfaceVariant,
                                  ),
                                ),
                              ),
                              ?action,
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        PageTitle(title ?? ""),
                      ],
                    ),
            )
          : const SizedBox.shrink();
      final bottomPad = (compact ? 104 : 126) + MediaQuery.paddingOf(c).bottom;
      final content = <Widget>[
        if (leading != null)
          Padding(
            padding: EdgeInsets.only(bottom: compact ? 8 : 14),
            child: leading,
          ),
        for (var i = 0; i < children.length; i++)
          Padding(
            padding: EdgeInsets.only(bottom: tokens.pageGap),
            child: Entrance(index: i + 1, child: children[i]),
          ),
        KeyboardScrollSpacer(baseBottom: bottomPad),
      ];
      if (compactHeader) {
        return Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(horizontal, 16, horizontal, 0),
              child: header,
            ),
            Expanded(
              child: ShaderMask(
                blendMode: BlendMode.dstIn,
                shaderCallback: (bounds) =>
                    const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.transparent, Colors.white],
                    ).createShader(
                      Rect.fromLTWH(bounds.left, bounds.top, bounds.width, 28),
                    ),
                child: KeyboardFocusRevealer(
                  child: ListView(
                    key: PageStorageKey(title ?? 'page'),
                    controller: scrollController,
                    padding: EdgeInsets.fromLTRB(
                      horizontal,
                      16,
                      horizontal,
                      bottomPad,
                    ),
                    children: content,
                  ),
                ),
              ),
            ),
          ],
        );
      }
      return KeyboardFocusRevealer(
        child: ListView(
          key: PageStorageKey(title ?? 'page'),
          controller: scrollController,
          padding: EdgeInsets.fromLTRB(
            horizontal,
            hasHeader ? 80 : 16,
            horizontal,
            bottomPad,
          ),
          children: hasHeader
              ? [header, const SizedBox(height: 16), ...content]
              : [...content],
        ),
      );
    },
  );
}

class SectionHeading extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const SectionHeading(this.text, {super.key, this.trailing});
  @override
  Widget build(BuildContext c) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 6, 2, 2),
    child: Row(
      children: [
        Expanded(
          child: Text(
            text,
            style: Theme.of(c).textTheme.titleMedium?.copyWith(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
            ),
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

class EmptyState extends StatelessWidget {
  final String title, detail;
  final IconData icon;
  const EmptyState(this.title, this.detail, this.icon, {super.key});
  @override
  Widget build(BuildContext c) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 30),
    child: Column(
      children: [
        Icon(icon, size: 30, color: Theme.of(c).colorScheme.onSurfaceVariant),
        const SizedBox(height: 16),
        Text(
          title,
          textAlign: TextAlign.center,
          style: Theme.of(c).textTheme.titleMedium,
        ),
        const SizedBox(height: 6),
        Text(
          detail,
          textAlign: TextAlign.center,
          style: TextStyle(color: Theme.of(c).colorScheme.onSurfaceVariant),
        ),
      ],
    ),
  );
}

class NumberValue extends StatelessWidget {
  final String value;
  final double size;
  const NumberValue(this.value, {super.key, this.size = 38});
  @override
  Widget build(BuildContext c) => AnimatedSwitcher(
    duration: Motion.duration(c, 150),
    transitionBuilder: (child, animation) => FadeTransition(
      opacity: animation,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, .08),
          end: Offset.zero,
        ).animate(animation),
        child: child,
      ),
    ),
    child: FittedBox(
      key: ValueKey(value),
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(
        value,
        style: TextStyle(
          fontFamily: 'Geist Mono',
          fontSize: size,
          letterSpacing: -1.4,
        ),
      ),
    ),
  );
}

class PillNavigation extends StatefulWidget {
  final int index;
  final ValueChanged<int> onChanged;
  final ValueChanged<String> onQuickAdd;
  final PageController? tabController;
  final ValueListenable<bool>? swiping;
  const PillNavigation({
    super.key,
    required this.index,
    required this.onChanged,
    required this.onQuickAdd,
    this.tabController,
    this.swiping,
  });
  @override
  State<PillNavigation> createState() => _PillNavigationState();
}

class _PillNavigationState extends State<PillNavigation>
    with TickerProviderStateMixin {
  final keys = List.generate(4, (_) => GlobalKey());
  final _plusKey = GlobalKey();
  final optionKeys = List.generate(5, (_) => GlobalKey());
  final track = GlobalKey();
  late final ElasticPillEngine _indicatorEngine = ElasticPillEngine(
    vsync: this,
    onSettled: _onIndicatorSettled,
  );
  AnimationController? _radialControllerInstance;

  AnimationController get _radialController => _radialControllerInstance ??=
      AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 420),
        reverseDuration: const Duration(milliseconds: 340),
      )..addStatusListener((status) {
        if (status == AnimationStatus.dismissed && _radialClosing) {
          _removeRadialEntry();
        }
      });
  List<Rect?> _tabRects = List<Rect?>.filled(4, null);
  double _trackWidth = 0.0;
  Size? _lastTrackSize;
  bool _tapDriven = false;
  bool _measureScheduled = false;
  bool _pendingSnap = false;
  PageController? _attachedController;
  UiStyle? _lastUiStyle;
  bool? _lastPillMode;
  Color? _lastIndicatorColor;
  double _indicatorTop = 0.0;
  double _indicatorHeight = 0.0;
  double _indicatorRadius = 18.0;
  OverlayEntry? _radialEntry;
  OverlayEntry? _tooltipEntry;
  int? hovered;
  final List<double> _press = List<double>.filled(4, 1.0);
  double _plusPress = 1.0;
  bool _longPressActive = false;
  bool _radialClosing = false;
  bool _dispatchingQuickAdd = false;
  int? _activePointer;
  Offset? _pointerDownPos;
  Offset? _lastPointerPos;
  Timer? _holdTimer;
  Offset? _lastPlusCenter;
  Timer? _tooltipTimer;

  static const labels = ['Home', 'Map', 'Sessions', 'Finance'];
  static const icons = [
    LucideIcons.house,
    LucideIcons.map,
    LucideIcons.table2,
    LucideIcons.philippinePeso,
  ];
  static const actions = ['session', 'expense', 'income', 'savings', 'rule'];
  static const actionLabels = [
    'Session / log',
    'Expense',
    'Income',
    'Savings',
    'Budget rule',
  ];
  static const actionIcons = [
    LucideIcons.clock3,
    LucideIcons.wallet,
    LucideIcons.plus,
    LucideIcons.piggyBank,
    LucideIcons.slidersHorizontal,
  ];

  bool get isRadialOpen => _radialEntry != null && !_radialClosing;

  @override
  void initState() {
    super.initState();
    _attachTabController(widget.tabController);
    _radialController;
    _scheduleMeasure(snap: true);
  }

  void _attachTabController(PageController? controller) {
    if (_attachedController == controller) return;
    _attachedController?.removeListener(_onTabControllerChanged);
    _attachedController = controller;
    _attachedController?.addListener(_onTabControllerChanged);
  }

  void _onIndicatorSettled() {
    _tapDriven = false;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final theme = Theme.of(context);
    final tokens = Design.styleOf(context);
    final style = tokens.style;
    final pillMode = tokens.pillNavIndicator;
    final indicatorColor = pillMode
        ? theme.colorScheme.primary.withValues(
            alpha: theme.brightness == Brightness.dark ? .22 : .14,
          )
        : theme.colorScheme.primary;
    final styleChanged =
        (_lastUiStyle != null && _lastUiStyle != style) ||
        (_lastPillMode != null && _lastPillMode != pillMode) ||
        (_lastIndicatorColor != null && _lastIndicatorColor != indicatorColor);
    _lastUiStyle = style;
    _lastPillMode = pillMode;
    _lastIndicatorColor = indicatorColor;
    if (styleChanged ||
        (MediaQuery.disableAnimationsOf(context) &&
            _indicatorEngine.isAnimating)) {
      final rect = _currentSelectedRect();
      if (rect != null && _trackWidth > 0) {
        _snapToRect(rect);
      } else {
        _scheduleMeasure(snap: true);
      }
    }
  }

  @override
  void didUpdateWidget(covariant PillNavigation oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tabController != widget.tabController) {
      _attachTabController(widget.tabController);
    }
    if (oldWidget.index != widget.index) {
      closeRadialMenu(immediate: true);
      _tapDriven = true;
      final rect = _currentSelectedRect();
      if (rect != null && _trackWidth > 0 && _indicatorEngine.isInitialized) {
        _animateToRect(rect);
      } else {
        _scheduleMeasure(snap: false);
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _showNavTooltip();
      });
    }
  }

  void _removeTooltip() {
    _tooltipTimer?.cancel();
    _tooltipTimer = null;
    _tooltipEntry?.remove();
    _tooltipEntry = null;
  }

  void _showNavTooltip([int? index]) {
    if (!mounted) return;
    final i = index ?? widget.index;
    if (i < 0 || i >= keys.length) return;
    final selectedKey = keys[i];
    final itemBox =
        selectedKey.currentContext?.findRenderObject() as RenderBox?;
    final overlay = Overlay.maybeOf(context);
    if (itemBox == null || !itemBox.hasSize || overlay == null) return;
    _removeTooltip();
    final center = itemBox.localToGlobal(Offset(itemBox.size.width / 2, 0));
    final label = labels[i];
    _tooltipEntry = OverlayEntry(
      builder: (c) => Positioned(
        left: center.dx - 80,
        top: center.dy - 36,
        width: 160,
        child: IgnorePointer(
          child: Center(child: _NavTooltip(label: label)),
        ),
      ),
    );
    overlay.insert(_tooltipEntry!);
    _tooltipTimer = Timer(const Duration(milliseconds: 1800), _removeTooltip);
  }

  Rect? _rectAtPage(double page) {
    if (_tabRects.every((r) => r == null)) return null;
    final p = page.clamp(0.0, (keys.length - 1).toDouble());
    final i = p.floor().clamp(0, keys.length - 1);
    final j = p.ceil().clamp(0, keys.length - 1);
    final a = _tabRects[i] ?? _tabRects[j];
    final b = _tabRects[j] ?? _tabRects[i];
    if (a == null || b == null) return null;
    return Rect.lerp(a, b, p - i);
  }

  Rect? _currentSelectedRect() {
    if (widget.index < 0 || widget.index >= _tabRects.length) return null;
    return _tabRects[widget.index];
  }

  ({
    double left,
    double right,
    double top,
    double height,
    double radius,
    double minBound,
    double maxBound,
    double minWidth,
    Color color,
  })
  _indicatorMetrics(Rect rect, AppStyleTokens tokens, ThemeData theme) {
    if (tokens.pillNavIndicator) {
      final dark = theme.brightness == Brightness.dark;
      final left = rect.left + 2.0;
      final right = math.max(left, rect.right - 2.0);
      return (
        left: left,
        right: right,
        top: rect.top + 1.0,
        height: math.max(0.0, rect.height - 2.0),
        radius: 18.0,
        minBound: 2.0,
        maxBound: math.max(2.0, _trackWidth - 2.0),
        minWidth: math.min(20.0, math.max(0.0, right - left)),
        color: theme.colorScheme.primary.withValues(alpha: dark ? .22 : .14),
      );
    }
    final isAtelier = tokens.style == UiStyle.atelier;
    final width = isAtelier ? 18.0 : 14.0;
    final height = isAtelier ? 2.0 : 3.0;
    final centerX = rect.center.dx;
    return (
      left: centerX - width * 0.5,
      right: centerX + width * 0.5,
      top: rect.bottom - 5.0,
      height: height,
      radius: isAtelier ? 1.0 : 2.0,
      minBound: 4.0,
      maxBound: math.max(4.0, _trackWidth - 4.0),
      minWidth: width,
      color: theme.colorScheme.primary,
    );
  }

  void _applyGeometry(
    double top,
    double height,
    double radius, {
    bool rebuild = false,
  }) {
    final changed =
        _indicatorTop != top ||
        _indicatorHeight != height ||
        _indicatorRadius != radius;
    _indicatorTop = top;
    _indicatorHeight = height;
    _indicatorRadius = radius;
    if (changed && rebuild && mounted) {
      setState(() {});
    }
  }

  void _snapToRect(Rect rect) {
    final metrics = _indicatorMetrics(
      rect,
      Design.styleOf(context),
      Theme.of(context),
    );
    _applyGeometry(metrics.top, metrics.height, metrics.radius, rebuild: true);
    _indicatorEngine.setBounds(
      minBound: metrics.minBound,
      maxBound: metrics.maxBound,
      minWidth: metrics.minWidth,
    );
    _indicatorEngine.snapTo(metrics.left, metrics.right, color: metrics.color);
  }

  void _animateToRect(Rect rect) {
    final metrics = _indicatorMetrics(
      rect,
      Design.styleOf(context),
      Theme.of(context),
    );
    _applyGeometry(metrics.top, metrics.height, metrics.radius, rebuild: true);
    _indicatorEngine.setBounds(
      minBound: metrics.minBound,
      maxBound: metrics.maxBound,
      minWidth: metrics.minWidth,
    );
    _indicatorEngine.animateTo(
      metrics.left,
      metrics.right,
      reducedMotion: MediaQuery.disableAnimationsOf(context),
      color: metrics.color,
    );
  }

  void _onTabControllerChanged() {
    if (_tapDriven || !mounted || _trackWidth <= 0) return;
    final controller = widget.tabController;
    if (controller == null || !controller.hasClients) return;
    final page = controller.page ?? widget.index.toDouble();
    final rect = _rectAtPage(page);
    if (rect == null) return;
    final tokens = Design.styleOf(context);
    final metrics = _indicatorMetrics(rect, tokens, Theme.of(context));
    _applyGeometry(metrics.top, metrics.height, metrics.radius);
    _indicatorEngine.setBounds(
      minBound: metrics.minBound,
      maxBound: metrics.maxBound,
      minWidth: metrics.minWidth,
    );
    var left = metrics.left;
    var right = metrics.right;
    if (!MediaQuery.disableAnimationsOf(context)) {
      final frac = (page - page.floorToDouble()).clamp(0.0, 1.0);
      final stretch =
          math.sin(frac * math.pi) * (tokens.pillNavIndicator ? 10.0 : 14.0);
      left -= stretch * 0.5;
      right += stretch * 0.5;
    }
    _indicatorEngine.setDirect(left, right, color: metrics.color);
  }

  void _scheduleMeasure({required bool snap}) {
    if (snap) _pendingSnap = true;
    if (_measureScheduled) return;
    _measureScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _measureScheduled = false;
      final shouldSnap = _pendingSnap;
      _pendingSnap = false;
      measure(snap: shouldSnap);
    });
  }

  void measure({bool snap = false}) {
    final parent = track.currentContext?.findRenderObject() as RenderBox?;
    if (!mounted || parent == null || !parent.hasSize) return;
    final rects = List<Rect?>.filled(keys.length, null);
    for (var i = 0; i < keys.length; i++) {
      final box = keys[i].currentContext?.findRenderObject() as RenderBox?;
      if (box != null && box.hasSize) {
        rects[i] = box.localToGlobal(Offset.zero, ancestor: parent) & box.size;
      }
    }
    _trackWidth = parent.size.width;
    final changed = !_sameRects(_tabRects, rects);
    _tabRects = rects;
    final next = _currentSelectedRect();
    if (next == null) return;
    if (snap || !_indicatorEngine.isInitialized) {
      _snapToRect(next);
    } else if (changed || _tapDriven) {
      _animateToRect(next);
    }
  }

  bool _sameRects(List<Rect?> a, List<Rect?> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  void _setPressed(int i, bool down) {
    if (!mounted) return;
    setState(() => _press[i] = down ? 0.9 : 1.0);
  }

  void _setPlusPressed(bool down) {
    if (!mounted || _plusPress == (down ? 0.9 : 1.0)) return;
    setState(() => _plusPress = down ? 0.9 : 1.0);
  }

  void _triggerQuickAdd(String kind) {
    if (_dispatchingQuickAdd) return;
    _dispatchingQuickAdd = true;
    scheduleMicrotask(() => _dispatchingQuickAdd = false);
    widget.onQuickAdd(kind);
  }

  Offset _resolvePlusCenter(BuildContext overlayContext) {
    final plusBox = _plusKey.currentContext?.findRenderObject() as RenderBox?;
    final overlayBox = overlayContext.findRenderObject() as RenderBox?;
    if (plusBox != null && plusBox.hasSize) {
      final center = plusBox.localToGlobal(
        Offset(plusBox.size.width / 2, plusBox.size.height / 2),
        ancestor: overlayBox,
      );
      _lastPlusCenter = center;
      return center;
    }
    final trackBox = track.currentContext?.findRenderObject() as RenderBox?;
    if (trackBox != null && trackBox.hasSize) {
      final center = trackBox.localToGlobal(
        Offset(trackBox.size.width / 2, trackBox.size.height / 2),
        ancestor: overlayBox,
      );
      _lastPlusCenter = center;
      return center;
    }
    return _lastPlusCenter ?? Offset.zero;
  }

  Offset _radialOffset(
    int index,
    int count,
    Size screen,
    EdgeInsets padding,
    Offset origin,
  ) {
    final arcSpan = count <= 1
        ? 0.0
        : math.min(math.pi * 0.84, (count - 1) * (math.pi / 4.6));
    final startAngle = -math.pi / 2 - arcSpan / 2;
    final angle = count <= 1
        ? -math.pi / 2
        : startAngle + index * (arcSpan / (count - 1));
    final maxHorizontal = math.min(
      origin.dx - padding.left - 34.0,
      screen.width - padding.right - origin.dx - 34.0,
    );
    final radius = math.min(118.0, maxHorizontal / 0.94).clamp(90.0, 126.0);
    final minX = padding.left + 32.0;
    final maxX = math.max(minX, screen.width - padding.right - 32.0);
    final minY = padding.top + 32.0;
    final maxY = math.max(minY, screen.height - padding.bottom - 32.0);
    final targetX = (origin.dx + radius * math.cos(angle)).clamp(minX, maxX);
    final targetY = (origin.dy + radius * math.sin(angle)).clamp(minY, maxY);
    return Offset(targetX - origin.dx, targetY - origin.dy);
  }

  ({double linear, double spring}) _radialItemProgress(
    int index,
    int count,
    bool disableAnimations,
  ) {
    final t = _radialController.value.clamp(0.0, 1.0);
    if (disableAnimations || count <= 1) {
      return (linear: t, spring: t);
    }
    final stagger = math.min(0.055, 0.24 / (count - 1));
    final span = 1.0 - stagger * (count - 1);
    final start = index * stagger;
    final u = ((t - start) / span).clamp(0.0, 1.0);
    final reversing =
        _radialClosing || _radialController.status == AnimationStatus.reverse;
    final spring = reversing
        ? 1.0 - Curves.easeInCubic.transform(1.0 - u)
        : Motion.settle.transform(u);
    return (linear: u, spring: spring);
  }

  double _plusRotationAngle(bool disableAnimations) {
    final t = _radialController.value.clamp(0.0, 1.0);
    if (disableAnimations) return t * (math.pi / 4);
    final reversing =
        _radialClosing || _radialController.status == AnimationStatus.reverse;
    final curved = reversing
        ? 1.0 - Motion.settle.transform(1.0 - t)
        : Motion.settle.transform(t);
    return curved * (math.pi / 4);
  }

  void _removeRadialEntry() {
    _radialClosing = false;
    hovered = null;
    _radialEntry?.remove();
    _radialEntry = null;
    if (mounted) setState(() {});
  }

  void toggleRadialMenu() {
    if (_longPressActive) return;
    if (isRadialOpen) {
      closeRadialMenu(feedback: true);
    } else {
      openRadialMenu();
    }
  }

  void openRadialMenu({bool fast = false}) {
    if (!mounted) return;
    ActionFeedback.tap();
    final overlay = Overlay.maybeOf(context);
    if (overlay == null) return;
    final themes = InheritedTheme.capture(from: context, to: overlay.context);
    _radialClosing = false;
    _radialController.duration = Motion.duration(context, fast ? 150 : 360);
    _radialController.reverseDuration = Motion.duration(context, 280);
    if (_radialEntry == null) {
      _radialEntry = OverlayEntry(
        builder: (overlayContext) =>
            themes.wrap(_buildRadialOverlay(overlayContext)),
      );
      overlay.insert(_radialEntry!);
    }
    if (MediaQuery.disableAnimationsOf(context)) {
      _radialController.value = 1.0;
    } else {
      final startValue = fast
          ? math.max(_radialController.value, 0.35)
          : _radialController.value;
      _radialController.forward(from: startValue);
    }
    setState(() {});
  }

  void closeRadialMenu({bool immediate = false, bool feedback = false}) {
    if (_radialEntry == null) return;
    if (feedback) ActionFeedback.tap();
    hovered = null;
    if (immediate || !mounted || MediaQuery.disableAnimationsOf(context)) {
      _radialController.stop();
      _radialController.value = 0.0;
      _removeRadialEntry();
      return;
    }
    if (_radialClosing) return;
    _radialClosing = true;
    _radialController.reverseDuration = Motion.duration(context, 280);
    _radialController.reverse();
    if (mounted) setState(() {});
  }

  void _updateRadialHover(Offset globalPosition) {
    if (!mounted) return;
    final media = MediaQuery.of(context);
    final screen = media.size;
    final safePadding = media.viewPadding;
    final overlay = Overlay.maybeOf(context);
    final origin = _resolvePlusCenter(overlay?.context ?? context);
    final delta = globalPosition - origin;
    final distFromOrigin = delta.distance;

    int? next;
    var bestOrbDistance = 40.0;
    for (var i = 0; i < actions.length; i++) {
      final targetCenter =
          origin +
          _radialOffset(i, actions.length, screen, safePadding, origin);
      final distance = (globalPosition - targetCenter).distance;
      if (distance <= bestOrbDistance) {
        bestOrbDistance = distance;
        next = i;
      }
    }

    if (next == null &&
        distFromOrigin >= 18.0 &&
        distFromOrigin <= 145.0 &&
        delta.dy <= 18.0) {
      final swipeAngle = math.atan2(delta.dy, delta.dx);
      var bestAngleDiff = 0.48;
      for (var i = 0; i < actions.length; i++) {
        final offset = _radialOffset(
          i,
          actions.length,
          screen,
          safePadding,
          origin,
        );
        final itemAngle = math.atan2(offset.dy, offset.dx);
        var diff = (swipeAngle - itemAngle).abs();
        if (diff > math.pi) diff = 2 * math.pi - diff;
        if (diff <= bestAngleDiff) {
          bestAngleDiff = diff;
          next = i;
        }
      }
    }

    if (next == hovered) return;
    hovered = next;
    if (next != null) ActionFeedback.tap();
    _radialEntry?.markNeedsBuild();
  }

  Widget _buildPlusOrb(BuildContext c, {required bool active}) {
    final scheme = Theme.of(c).colorScheme;
    final dark = Theme.of(c).brightness == Brightness.dark;
    final tokens = Design.styleOf(c);
    final disableAnimations = MediaQuery.disableAnimationsOf(c);
    final isAtelier = tokens.style == UiStyle.atelier;
    final isCupertino =
        tokens.style == UiStyle.cupertino ||
        tokens.style == UiStyle.liquidGlass;
    return AnimatedBuilder(
      animation: _radialController,
      builder: (context, _) {
        final progress = _radialController.value.clamp(0.0, 1.0);
        final angle = _plusRotationAngle(disableAnimations);
        return Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: isAtelier
                ? LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      scheme.primaryContainer.withValues(
                        alpha: .85 + .15 * progress,
                      ),
                      scheme.surfaceContainerLow,
                    ],
                  )
                : LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Colors.white.withValues(
                        alpha: dark
                            ? ((isCupertino ? .20 : .16) + .10 * progress)
                            : ((isCupertino ? .82 : .72) + .14 * progress),
                      ),
                      scheme.onSurface.withValues(
                        alpha: dark
                            ? (.08 + .08 * progress)
                            : (.05 + .06 * progress),
                      ),
                    ],
                  ),
            border: Border.all(
              color: isAtelier
                  ? scheme.outlineVariant
                  : Colors.white.withValues(
                      alpha: dark
                          ? ((isCupertino ? .28 : .22) + .12 * progress)
                          : ((isCupertino ? .86 : .78) + .12 * progress),
                    ),
              width: isAtelier ? tokens.borderWidth : 0.9,
            ),
            boxShadow: isAtelier
                ? null
                : [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: dark ? .26 : .10),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
          ),
          child: Center(
            child: Transform.rotate(
              angle: angle,
              child: Icon(
                LucideIcons.plus,
                size: 17,
                color: isAtelier
                    ? scheme.primary
                    : active
                    ? scheme.onSurface
                    : scheme.onSurface.withValues(alpha: .92),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildRadialOverlay(BuildContext overlayContext) {
    final media = MediaQuery.of(overlayContext);
    final screen = media.size;
    final safePadding = media.viewPadding;
    final disableAnimations = media.disableAnimations;
    final scheme = Theme.of(overlayContext).colorScheme;
    final dark = Theme.of(overlayContext).brightness == Brightness.dark;
    final tokens = Design.styleOf(overlayContext);
    final origin = _resolvePlusCenter(overlayContext);
    const orbSize = 48.0;
    final targets = List<Offset>.generate(
      actions.length,
      (i) => _radialOffset(i, actions.length, screen, safePadding, origin),
      growable: false,
    );
    final orbBodies = List<Widget>.generate(
      actions.length,
      (i) => RepaintBoundary(
        child: _RadialActionOrb(
          key: optionKeys[i],
          size: orbSize,
          icon: actionIcons[i],
          hovered: hovered == i,
          scheme: scheme,
          dark: dark,
        ),
      ),
      growable: false,
    );
    return Material(
      type: MaterialType.transparency,
      child: Stack(
        key: const ValueKey('radial-action-menu'),
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _radialController,
              builder: (c, _) {
                final t = _radialController.value.clamp(0.0, 1.0);
                final scrimAlpha =
                    (dark ? 0.34 : 0.16) * Curves.easeOut.transform(t);
                return GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: () => closeRadialMenu(feedback: true),
                  onPanStart: (d) => _updateRadialHover(d.globalPosition),
                  onPanUpdate: (d) => _updateRadialHover(d.globalPosition),
                  onPanEnd: (d) {
                    _updateRadialHover(d.globalPosition);
                    final selection = hovered;
                    closeRadialMenu();
                    if (selection != null) _triggerQuickAdd(actions[selection]);
                  },
                  child: ColoredBox(
                    color: Colors.black.withValues(alpha: scrimAlpha),
                  ),
                );
              },
            ),
          ),
          for (var i = 0; i < actions.length; i++)
            Positioned(
              left: origin.dx + targets[i].dx - orbSize / 2,
              top: origin.dy + targets[i].dy - orbSize / 2,
              width: orbSize,
              height: orbSize,
              child: AnimatedBuilder(
                animation: _radialController,
                child: Semantics(
                  button: true,
                  selected: hovered == i,
                  label: actionLabels[i],
                  child: GestureDetector(
                    key: ValueKey('radial-action-${actions[i]}'),
                    behavior: HitTestBehavior.opaque,
                    onTapDown: (_) {
                      if (_radialClosing) return;
                      if (hovered != i) {
                        hovered = i;
                        ActionFeedback.tap();
                        _radialEntry?.markNeedsBuild();
                      }
                    },
                    onTapCancel: () {
                      if (hovered == i) {
                        hovered = null;
                        _radialEntry?.markNeedsBuild();
                      }
                    },
                    onTap: () {
                      if (_radialClosing) return;
                      final selectedAction = actions[i];
                      closeRadialMenu();
                      _triggerQuickAdd(selectedAction);
                    },
                    child: orbBodies[i],
                  ),
                ),
                builder: (c, child) {
                  final progress = _radialItemProgress(
                    i,
                    actions.length,
                    disableAnimations,
                  );
                  final dx = targets[i].dx * (progress.spring - 1.0);
                  final dy = targets[i].dy * (progress.spring - 1.0);
                  final scale = progress.spring.clamp(0.0, 1.15);
                  final opacity = Curves.easeOut
                      .transform(progress.linear)
                      .clamp(0.0, 1.0);
                  return IgnorePointer(
                    ignoring: _radialClosing || progress.linear < 0.08,
                    child: Transform.translate(
                      offset: Offset(dx, dy),
                      child: Transform.scale(
                        scale: scale,
                        alignment: Alignment.center,
                        child: Opacity(opacity: opacity, child: child),
                      ),
                    ),
                  );
                },
              ),
            ),
          if (hovered != null)
            Positioned(
              left: (origin.dx - 96).clamp(
                safePadding.left + 12.0,
                math.max(
                  safePadding.left + 12.0,
                  screen.width - safePadding.right - 204.0,
                ),
              ),
              top: math.max(safePadding.top + 12.0, origin.dy - 62.0),
              width: 192,
              child: IgnorePointer(
                child: Center(
                  child: Container(
                    key: const ValueKey('radial-active-label'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.surface.withValues(alpha: dark ? .94 : .97),
                      borderRadius: BorderRadius.circular(
                        tokens.style == UiStyle.atelier
                            ? tokens.controlRadius
                            : 999,
                      ),
                      border: Border.all(
                        color:
                            dark &&
                                (tokens.style == UiStyle.cupertino ||
                                    tokens.style == UiStyle.liquidGlass)
                            ? Colors.white.withValues(alpha: .16)
                            : scheme.outlineVariant.withValues(
                                alpha: dark ? .45 : .65,
                              ),
                        width: tokens.borderWidth,
                      ),
                      boxShadow: tokens.flatSurfaces
                          ? null
                          : [
                              BoxShadow(
                                color: Colors.black.withValues(
                                  alpha: dark ? .40 : .14,
                                ),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
                    ),
                    child: Text(
                      actionLabels[hovered!],
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        height: 1.15,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.1,
                        color: scheme.onSurface,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          Positioned(
            left: origin.dx - 19,
            top: origin.dy - 19,
            width: 38,
            height: 38,
            child: Listener(
              key: const ValueKey('radial-close-button'),
              behavior: HitTestBehavior.opaque,
              onPointerDown: _onPlusPointerDown,
              onPointerMove: _onPlusPointerMove,
              onPointerUp: _onPlusPointerUp,
              onPointerCancel: _onPlusPointerCancel,
              child: Center(child: _buildPlusOrb(overlayContext, active: true)),
            ),
          ),
        ],
      ),
    );
  }

  void _startHoldDrag(Offset globalPosition, {bool fast = false}) {
    if (!mounted) return;
    _setPlusPressed(false);
    _longPressActive = true;
    hovered = null;
    if (!isRadialOpen) {
      openRadialMenu(fast: fast);
    }
    _updateRadialHover(globalPosition);
  }

  void _onPlusPointerDown(PointerDownEvent e) {
    _holdTimer?.cancel();
    _activePointer = e.pointer;
    _pointerDownPos = e.position;
    _lastPointerPos = e.position;
    _longPressActive = false;
    _setPlusPressed(true);
    _holdTimer = Timer(const Duration(milliseconds: 140), () {
      if (_activePointer == e.pointer && !_longPressActive) {
        _startHoldDrag(_lastPointerPos ?? e.position, fast: true);
      }
    });
  }

  void _onPlusPointerMove(PointerMoveEvent e) {
    if (_activePointer != e.pointer) return;
    _lastPointerPos = e.position;
    if (!_longPressActive) {
      final down = _pointerDownPos ?? e.position;
      if ((e.position - down).distance > 4.0) {
        _holdTimer?.cancel();
        _startHoldDrag(e.position, fast: true);
      }
      return;
    }
    if (_radialEntry != null) {
      _updateRadialHover(e.position);
    }
  }

  void _onPlusPointerUp(PointerUpEvent e) {
    if (_activePointer != e.pointer) return;
    _holdTimer?.cancel();
    _activePointer = null;
    _pointerDownPos = null;
    _lastPointerPos = null;
    _setPlusPressed(false);
    if (_longPressActive) {
      if (_radialEntry == null) {
        _longPressActive = false;
        return;
      }
      _updateRadialHover(e.position);
      final selection = hovered;
      _longPressActive = false;
      closeRadialMenu();
      if (selection != null) _triggerQuickAdd(actions[selection]);
      return;
    }
    toggleRadialMenu();
  }

  void _onPlusPointerCancel(PointerCancelEvent e) {
    if (_activePointer != null && _activePointer != e.pointer) return;
    _holdTimer?.cancel();
    _activePointer = null;
    _pointerDownPos = null;
    _lastPointerPos = null;
    _setPlusPressed(false);
    if (_longPressActive) {
      _longPressActive = false;
      closeRadialMenu();
    }
  }

  @override
  void dispose() {
    _holdTimer?.cancel();
    _attachedController?.removeListener(_onTabControllerChanged);
    closeRadialMenu(immediate: true);
    _removeTooltip();
    _radialControllerInstance?.dispose();
    _indicatorEngine.dispose();
    super.dispose();
  }

  Widget _buildTabItem(BuildContext c, int i) {
    final scheme = Theme.of(c).colorScheme;
    final tokens = Design.styleOf(c);
    final selected = widget.index == i;
    final color = selected
        ? (tokens.pillNavIndicator ? scheme.primary : scheme.onSurface)
        : scheme.onSurfaceVariant.withValues(alpha: .82);
    return Expanded(
      child: Semantics(
        selected: selected,
        button: true,
        label: labels[i],
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => _setPressed(i, true),
          onTapCancel: () => _setPressed(i, false),
          onTapUp: (_) => _setPressed(i, false),
          onTap: () {
            closeRadialMenu();
            _showNavTooltip(i);
            widget.onChanged(i);
          },
          child: SizedBox(
            key: keys[i],
            height: 38,
            child: AnimatedScale(
              scale: _press[i],
              duration: Motion.duration(c, 120),
              curve: Curves.easeOutCubic,
              child: AnimatedOpacity(
                duration: Motion.duration(c, 160),
                opacity: selected ? 1.0 : 0.72,
                child: Center(child: Icon(icons[i], size: 20, color: color)),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext c) {
    final tokens = Design.styleOf(c);
    final navRadius = tokens.navRadius;
    return Semantics(
      label:
          'Navigation. Tap center to expand actions, or hold and drag to add.',
      customSemanticsActions: {
        const CustomSemanticsAction(label: 'Add session or log'): () =>
            _triggerQuickAdd('session'),
        const CustomSemanticsAction(label: 'Add expense'): () =>
            _triggerQuickAdd('expense'),
        const CustomSemanticsAction(label: 'Add income'): () =>
            _triggerQuickAdd('income'),
        const CustomSemanticsAction(label: 'Add savings'): () =>
            _triggerQuickAdd('savings'),
        const CustomSemanticsAction(label: 'Add budget rule'): () =>
            _triggerQuickAdd('rule'),
      },
      child: Listener(
        onPointerCancel: _onPlusPointerCancel,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(navRadius),
            boxShadow: LiquidGlassStyle.shadows(c),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(navRadius),
            child: ValueListenableBuilder<bool>(
              valueListenable:
                  widget.swiping ?? const AlwaysStoppedAnimation(false),
              builder: (context, swiping, child) => GlassContainer(
                useOwnLayer: true,
                shape: LiquidRoundedSuperellipse(borderRadius: navRadius),
                settings: LiquidGlassStyle.settingsFor(c, swiping: swiping),
                padding: EdgeInsets.zero,
                child: child!,
              ),
              child: Container(
                height: 46,
                width: 252,
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                decoration: LiquidGlassStyle.surfaceDecoration(
                  c,
                  radius: navRadius,
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    if (_lastTrackSize != constraints.biggest) {
                      _lastTrackSize = constraints.biggest;
                      _scheduleMeasure(snap: true);
                    }
                    return Stack(
                      key: track,
                      clipBehavior: Clip.none,
                      alignment: Alignment.center,
                      children: [
                        Positioned.fill(
                          child: IgnorePointer(
                            child: RepaintBoundary(
                              child: CustomPaint(
                                key: const ValueKey('pill-nav-indicator'),
                                painter: ElasticPillPainter(
                                  engine: _indicatorEngine,
                                  radius: _indicatorRadius,
                                  fixedTop: _indicatorTop,
                                  fixedHeight: _indicatorHeight,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Row(
                          children: [
                            _buildTabItem(c, 0),
                            _buildTabItem(c, 1),
                            Semantics(
                              button: true,
                              toggled: isRadialOpen,
                              label: isRadialOpen
                                  ? 'Close quick actions'
                                  : 'Quick actions',
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onHorizontalDragStart: (_) {},
                                onHorizontalDragUpdate: (_) {},
                                onVerticalDragStart: (_) {},
                                onVerticalDragUpdate: (_) {},
                                child: Listener(
                                  key: const ValueKey('nav-plus-button'),
                                  behavior: HitTestBehavior.opaque,
                                  onPointerDown: _onPlusPointerDown,
                                  onPointerMove: _onPlusPointerMove,
                                  onPointerUp: _onPlusPointerUp,
                                  onPointerCancel: _onPlusPointerCancel,
                                  child: SizedBox(
                                    key: _plusKey,
                                    width: 38,
                                    height: 38,
                                    child: AnimatedScale(
                                      scale: _plusPress,
                                      duration: Motion.duration(c, 120),
                                      curve: Curves.easeOutCubic,
                                      child: Center(
                                        child: _buildPlusOrb(
                                          c,
                                          active: isRadialOpen,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            _buildTabItem(c, 2),
                            _buildTabItem(c, 3),
                          ],
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RadialActionOrb extends StatelessWidget {
  final double size;
  final IconData icon;
  final bool hovered;
  final ColorScheme scheme;
  final bool dark;

  const _RadialActionOrb({
    super.key,
    required this.size,
    required this.icon,
    required this.hovered,
    required this.scheme,
    required this.dark,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = Design.styleOf(context);
    return Transform.scale(
      scale: hovered ? 1.12 : 1.0,
      alignment: Alignment.center,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: hovered
              ? scheme.primaryContainer
              : scheme.surface.withValues(alpha: dark ? .92 : .96),
          border: Border.all(
            color: hovered
                ? scheme.primary.withValues(alpha: .85)
                : dark &&
                      (tokens.style == UiStyle.cupertino ||
                          tokens.style == UiStyle.liquidGlass)
                ? Colors.white.withValues(alpha: .16)
                : scheme.outlineVariant.withValues(alpha: dark ? .45 : .65),
            width: hovered ? 1.5 : tokens.borderWidth,
          ),
          boxShadow: tokens.flatSurfaces && !hovered
              ? null
              : [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: dark ? .36 : .14),
                    blurRadius: hovered ? 14 : 10,
                    offset: const Offset(0, 4),
                  ),
                ],
        ),
        child: SizedBox(
          width: size,
          height: size,
          child: Center(
            child: Icon(
              icon,
              size: 22,
              color: hovered ? scheme.onPrimaryContainer : scheme.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}

class RadialQuickAction {
  final String id;
  final String label;
  final IconData icon;
  const RadialQuickAction({
    required this.id,
    required this.label,
    required this.icon,
  });
}

/// Anchored circular radial quick-add overlay that opens at [origin] and
/// aims its arc inward so orbs stay clear of screen edges.
void showRadialQuickAdd({
  required BuildContext context,
  required Offset origin,
  required List<RadialQuickAction> actions,
  required ValueChanged<String> onSelected,
}) {
  if (actions.isEmpty) return;
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  ActionFeedback.tap();
  final themes = InheritedTheme.capture(from: context, to: overlay.context);
  late OverlayEntry entry;
  var removed = false;
  void remove() {
    if (removed) return;
    removed = true;
    entry.remove();
    entry.dispose();
  }

  entry = OverlayEntry(
    builder: (overlayContext) => themes.wrap(
      _AnchoredRadialOverlay(
        origin: origin,
        actions: actions,
        onSelected: (id) {
          remove();
          onSelected(id);
        },
        onDismiss: remove,
      ),
    ),
  );
  overlay.insert(entry);
}

class _AnchoredRadialOverlay extends StatefulWidget {
  final Offset origin;
  final List<RadialQuickAction> actions;
  final ValueChanged<String> onSelected;
  final VoidCallback onDismiss;
  const _AnchoredRadialOverlay({
    required this.origin,
    required this.actions,
    required this.onSelected,
    required this.onDismiss,
  });

  @override
  State<_AnchoredRadialOverlay> createState() => _AnchoredRadialOverlayState();
}

class _AnchoredRadialOverlayState extends State<_AnchoredRadialOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 300),
    reverseDuration: const Duration(milliseconds: 220),
  );
  int? _hovered;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    _controller.addStatusListener((status) {
      if (status == AnimationStatus.dismissed && _closing) {
        widget.onDismiss();
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final d = Motion.duration(context, 300);
      if (d == Duration.zero) {
        _controller.value = 1;
      } else {
        _controller.duration = d;
        _controller.reverseDuration = Motion.duration(context, 220);
        _controller.forward(from: 0);
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _close({String? selectedId}) {
    if (_closing) return;
    _closing = true;
    ActionFeedback.tap();
    void finish() {
      if (selectedId != null) {
        widget.onSelected(selectedId);
      } else {
        widget.onDismiss();
      }
    }

    if (!mounted || MediaQuery.disableAnimationsOf(context)) {
      finish();
      return;
    }
    _controller.reverse().whenComplete(finish);
  }

  List<Offset> _offsets(Size screen, EdgeInsets safePadding) {
    final count = widget.actions.length;
    final origin = widget.origin;
    final rightEdge = origin.dx > screen.width * 0.62;
    final leftEdge = origin.dx < screen.width * 0.38;
    final topEdge = origin.dy < screen.height * 0.34;
    final bottomEdge = origin.dy > screen.height * 0.68;

    final double centerAngle;
    final double arcSpan;
    if (rightEdge && topEdge) {
      centerAngle = math.pi * 0.78;
      arcSpan = math.min(math.pi * 0.62, (count - 1) * (math.pi / 6.2));
    } else if (rightEdge && bottomEdge) {
      centerAngle = -math.pi * 0.75;
      arcSpan = math.min(math.pi * 0.62, (count - 1) * (math.pi / 6.0));
    } else if (rightEdge) {
      centerAngle = math.pi;
      arcSpan = math.min(math.pi * 0.78, (count - 1) * (math.pi / 5.4));
    } else if (leftEdge && topEdge) {
      centerAngle = math.pi * 0.22;
      arcSpan = math.min(math.pi * 0.62, (count - 1) * (math.pi / 6.2));
    } else if (leftEdge) {
      centerAngle = 0;
      arcSpan = math.min(math.pi * 0.78, (count - 1) * (math.pi / 5.4));
    } else if (topEdge) {
      centerAngle = math.pi / 2;
      arcSpan = math.min(math.pi * 0.80, (count - 1) * (math.pi / 5.0));
    } else {
      centerAngle = -math.pi / 2;
      arcSpan = math.min(math.pi * 0.84, (count - 1) * (math.pi / 4.8));
    }

    final radius = (count >= 6 ? 124.0 : 112.0).clamp(
      96.0,
      math.max(96.0, math.min(screen.width, screen.height) * 0.34),
    );
    final minX = safePadding.left + 32.0;
    final maxX = math.max(minX, screen.width - safePadding.right - 32.0);
    final minY = safePadding.top + 32.0;
    final maxY = math.max(minY, screen.height - safePadding.bottom - 32.0);
    final startAngle = centerAngle - arcSpan / 2;

    return List<Offset>.generate(count, (i) {
      final angle = count <= 1
          ? centerAngle
          : startAngle + i * (arcSpan / (count - 1));
      final tx = (origin.dx + radius * math.cos(angle)).clamp(minX, maxX);
      final ty = (origin.dy + radius * math.sin(angle)).clamp(minY, maxY);
      return Offset(tx - origin.dx, ty - origin.dy);
    }, growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final screen = media.size;
    final safePadding = media.viewPadding;
    final disableAnimations = media.disableAnimations;
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final tokens = Design.styleOf(context);
    final origin = widget.origin;
    final targets = _offsets(screen, safePadding);
    const orbSize = 48.0;

    return Material(
      type: MaterialType.transparency,
      child: Stack(
        key: const ValueKey('anchored-radial-menu'),
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _controller,
              builder: (_, _) {
                final t = _controller.value.clamp(0.0, 1.0);
                final scrimAlpha =
                    (dark ? 0.38 : 0.20) * Curves.easeOut.transform(t);
                return GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: () => _close(),
                  child: ColoredBox(
                    color: Colors.black.withValues(alpha: scrimAlpha),
                  ),
                );
              },
            ),
          ),
          for (var i = 0; i < widget.actions.length; i++)
            Positioned(
              left: origin.dx + targets[i].dx - orbSize / 2,
              top: origin.dy + targets[i].dy - orbSize / 2,
              width: orbSize,
              height: orbSize,
              child: AnimatedBuilder(
                animation: _controller,
                builder: (_, child) {
                  final rawT = _controller.value.clamp(0.0, 1.0);
                  final spring = disableAnimations
                      ? rawT
                      : _closing
                      ? 1.0 - Curves.easeInCubic.transform(1.0 - rawT)
                      : Motion.settle.transform(rawT);
                  return Transform.translate(
                    offset: Offset(
                      targets[i].dx * (spring - 1.0),
                      targets[i].dy * (spring - 1.0),
                    ),
                    child: Transform.scale(
                      scale: spring.clamp(0.0, 1.12),
                      child: Opacity(
                        opacity: Curves.easeOut.transform(rawT),
                        child: child,
                      ),
                    ),
                  );
                },
                child: Tooltip(
                  message: widget.actions[i].label,
                  child: Semantics(
                    button: true,
                    selected: _hovered == i,
                    label: widget.actions[i].label,
                    child: GestureDetector(
                      key: ValueKey('radial-action-${widget.actions[i].id}'),
                      behavior: HitTestBehavior.opaque,
                      onTapDown: (_) => setState(() => _hovered = i),
                      onTapCancel: () {
                        if (_hovered == i) setState(() => _hovered = null);
                      },
                      onTap: () => _close(selectedId: widget.actions[i].id),
                      child: _RadialActionOrb(
                        size: orbSize,
                        icon: widget.actions[i].icon,
                        hovered: _hovered == i,
                        scheme: scheme,
                        dark: dark,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          for (var i = 0; i < widget.actions.length; i++)
            Positioned(
              left: (origin.dx + targets[i].dx - 44).clamp(
                safePadding.left + 8.0,
                math.max(
                  safePadding.left + 8.0,
                  screen.width - safePadding.right - 96.0,
                ),
              ),
              top: (origin.dy + targets[i].dy + orbSize / 2 + 3).clamp(
                safePadding.top + 8.0,
                screen.height - safePadding.bottom - 26.0,
              ),
              width: 88,
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: _controller,
                  builder: (_, child) => Opacity(
                    opacity: Curves.easeOut.transform(
                      _controller.value.clamp(0.0, 1.0),
                    ),
                    child: child,
                  ),
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.surface.withValues(
                          alpha: dark ? .92 : .96,
                        ),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: scheme.outlineVariant.withValues(
                            alpha: dark ? .55 : .75,
                          ),
                          width: tokens.borderWidth,
                        ),
                      ),
                      child: Text(
                        widget.actions[i].label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: scheme.onSurface,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          Positioned(
            left: origin.dx - 20,
            top: origin.dy - 20,
            width: 40,
            height: 40,
            child: Semantics(
              button: true,
              label: 'Close quick actions',
              child: Material(
                color: scheme.surface.withValues(alpha: dark ? .95 : .98),
                shape: CircleBorder(
                  side: BorderSide(
                    color: scheme.outlineVariant,
                    width: tokens.borderWidth,
                  ),
                ),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => _close(),
                  child: AnimatedBuilder(
                    animation: _controller,
                    builder: (_, child) => Transform.rotate(
                      angle: _controller.value.clamp(0.0, 1.0) * (math.pi / 4),
                      child: child,
                    ),
                    child: Icon(
                      LucideIcons.plus,
                      size: 18,
                      color: scheme.onSurface,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

enum ToastTone { accent, positive, warning, error }

final _toastDismissals = Expando<VoidCallback>();

void toast(
  BuildContext c,
  String message, {
  bool error = false,
  IconData? icon,
  String? subtitle,
  String? actionLabel,
  VoidCallback? onAction,
  ToastTone? tone,
}) {
  final overlay = Overlay.of(c, rootOverlay: true);
  _toastDismissals[overlay]?.call();
  late OverlayEntry entry;
  var dismissed = false;
  void dismiss() {
    if (dismissed) return;
    dismissed = true;
    _toastDismissals[overlay] = null;
    entry.remove();
    entry.dispose();
  }

  final themes = InheritedTheme.capture(from: c, to: overlay.context);
  final resolvedTone = tone ?? (error ? ToastTone.error : ToastTone.accent);
  entry = OverlayEntry(
    builder: (c) => Positioned(
      top: MediaQuery.paddingOf(c).top + 16,
      left: MediaQuery.paddingOf(c).left + 16,
      right: MediaQuery.paddingOf(c).right + 16,
      child: themes.wrap(
        Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 560,
              maxHeight: math.max(80, MediaQuery.sizeOf(c).height * .4),
            ),
            child: _Toast(
              message: message,
              error: error,
              icon: icon,
              subtitle: subtitle,
              actionLabel: actionLabel,
              onAction: onAction,
              tone: resolvedTone,
              done: dismiss,
            ),
          ),
        ),
      ),
    ),
  );
  overlay.insert(entry);
  _toastDismissals[overlay] = dismiss;
}

class _Toast extends StatefulWidget {
  final String message;
  final bool error;
  final IconData? icon;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;
  final ToastTone tone;
  final VoidCallback done;
  const _Toast({
    required this.message,
    required this.error,
    this.icon,
    this.subtitle,
    this.actionLabel,
    this.onAction,
    this.tone = ToastTone.accent,
    required this.done,
  });
  @override
  State<_Toast> createState() => _ToastState();
}

class _ToastState extends State<_Toast> with SingleTickerProviderStateMixin {
  late final controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 350),
    reverseDuration: const Duration(milliseconds: 260),
  );
  Timer? timer;
  double _dragY = 0;
  bool _dismissing = false;

  @override
  void initState() {
    super.initState();
    timer = Timer(Duration(seconds: widget.error ? 8 : 4), _dismissAnimated);
  }

  Future<void> _dismissAnimated() async {
    if (_dismissing || !mounted) return;
    _dismissing = true;
    timer?.cancel();
    try {
      await controller.reverse().orCancel;
      if (mounted) widget.done();
    } on TickerCanceled {
      /* Overlay was already dismissed. */
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    controller.duration = Motion.duration(context, 350);
    controller.reverseDuration = Motion.duration(context, 260);
    if (MediaQuery.disableAnimationsOf(context)) {
      controller.stop();
      controller.value = 1;
    } else {
      controller.forward();
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    controller.dispose();
    super.dispose();
  }

  Color _toneColor(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final tokens = Design.styleOf(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return switch (widget.tone) {
      ToastTone.error => colors.error,
      ToastTone.positive => tokens.positiveColor,
      ToastTone.warning =>
        dark ? const Color(0xfffbbf24) : const Color(0xffd97706),
      ToastTone.accent => colors.primary,
    };
  }

  @override
  Widget build(BuildContext c) {
    final theme = Theme.of(c);
    final tokens = Design.styleOf(c);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final toneColor = _toneColor(c);
    final tintBorder = switch (widget.tone) {
      ToastTone.error ||
      ToastTone.positive ||
      ToastTone.warning => toneColor.withValues(alpha: dark ? 0.34 : 0.28),
      ToastTone.accent => null,
    };
    final curved = CurvedAnimation(
      parent: controller,
      curve: Motion.settle,
      reverseCurve: Motion.curve,
    );
    final hasSubtitle =
        widget.subtitle != null && widget.subtitle!.trim().isNotEmpty;
    final hasAction =
        widget.actionLabel != null &&
        widget.actionLabel!.trim().isNotEmpty &&
        widget.onAction != null;

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onVerticalDragUpdate: (details) {
        if (_dismissing) return;
        final next = _dragY + details.delta.dy;
        setState(() => _dragY = next < 0 ? next : next * 0.15);
      },
      onVerticalDragEnd: (details) {
        if (_dismissing) return;
        final velocity = details.primaryVelocity ?? 0;
        if (_dragY < -24 || velocity < -260) {
          _dismissAnimated();
        } else {
          setState(() => _dragY = 0);
        }
      },
      onVerticalDragCancel: () {
        if (!_dismissing && _dragY != 0) setState(() => _dragY = 0);
      },
      child: Transform.translate(
        offset: Offset(0, _dragY),
        child: FadeTransition(
          opacity: controller,
          child: SlideTransition(
            position: Tween(
              begin: const Offset(0, -.25),
              end: Offset.zero,
            ).animate(curved),
            child: ScaleTransition(
              scale: Tween(begin: 0.95, end: 1.0).animate(curved),
              child: Material(
                color: Colors.transparent,
                child: Surface(
                  key: const ValueKey('top-toast-pill'),
                  floating: true,
                  borderColor: tintBorder,
                  borderRadius: BorderRadius.circular(tokens.controlRadius + 6),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  child: Semantics(
                    liveRegion: true,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: toneColor.withValues(
                              alpha: dark ? 0.16 : 0.12,
                            ),
                            borderRadius: BorderRadius.circular(9),
                            border: Border.all(
                              color: toneColor.withValues(
                                alpha: dark ? 0.30 : 0.24,
                              ),
                              width: 1,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Icon(
                            widget.error
                                ? LucideIcons.circleAlert
                                : widget.icon ?? LucideIcons.circleCheck,
                            size: 16,
                            color: toneColor,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Flexible(
                          child: SingleChildScrollView(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  widget.message,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    height: 1.25,
                                  ),
                                ),
                                if (hasSubtitle) ...[
                                  const SizedBox(height: 1),
                                  Text(
                                    widget.subtitle!,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      fontSize: 12,
                                      color: colors.onSurfaceVariant,
                                      height: 1.25,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                        if (hasAction) ...[
                          const SizedBox(width: 8),
                          TextButton(
                            onPressed: withFeedback(() {
                              final action = widget.onAction;
                              widget.done();
                              action?.call();
                            }),
                            style: TextButton.styleFrom(
                              foregroundColor: toneColor,
                              backgroundColor: toneColor.withValues(
                                alpha: dark ? 0.14 : 0.10,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              minimumSize: const Size(0, 28),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            child: Text(
                              widget.actionLabel!,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(width: 8),
                        IconButton(
                          tooltip: 'Dismiss message',
                          onPressed: withFeedback(widget.done),
                          style: IconButton.styleFrom(
                            padding: EdgeInsets.zero,
                            minimumSize: const Size(20, 20),
                            maximumSize: const Size(20, 20),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            visualDensity: VisualDensity.standard,
                            foregroundColor: colors.onSurfaceVariant,
                          ),
                          icon: const Icon(LucideIcons.x, size: 18),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class BounceFilterChip extends StatefulWidget {
  final Widget label;
  final bool selected;
  final ValueChanged<bool> onSelected;
  const BounceFilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onSelected,
  });
  @override
  State<BounceFilterChip> createState() => _BounceFilterChipState();
}

class _BounceFilterChipState extends State<BounceFilterChip> {
  double scale = 1;
  Timer? timer;
  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) => AnimatedScale(
    scale: MediaQuery.disableAnimationsOf(c) ? 1 : scale,
    duration: Motion.duration(c, 250),
    curve: Motion.settle,
    child: FilterChip(
      label: widget.label,
      selected: widget.selected,
      onSelected: (v) {
        ActionFeedback.tap();
        widget.onSelected(v);
        if (!MediaQuery.disableAnimationsOf(c)) {
          setState(() => scale = 1.08);
          timer?.cancel();
          timer = Timer(const Duration(milliseconds: 150), () {
            if (mounted) {
              setState(() => scale = 1);
            }
          });
        }
      },
    ),
  );
}

class _NavTooltip extends StatefulWidget {
  final String label;
  const _NavTooltip({required this.label});

  @override
  State<_NavTooltip> createState() => _NavTooltipState();
}

class _NavTooltipState extends State<_NavTooltip>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 180),
    reverseDuration: const Duration(milliseconds: 220),
  )..forward();
  late final Timer _hide = Timer(const Duration(milliseconds: 1400), () {
    if (mounted) _c.reverse();
  });

  @override
  void dispose() {
    _hide.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final tokens = Design.styleOf(context);
    final fade = CurvedAnimation(
      parent: _c,
      curve: Curves.easeOut,
      reverseCurve: Curves.easeIn,
    );
    return Material(
      type: MaterialType.transparency,
      child: FadeTransition(
        opacity: fade,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.2),
            end: Offset.zero,
          ).animate(CurvedAnimation(parent: _c, curve: Curves.easeOutCubic)),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: scheme.surface.withValues(alpha: dark ? .94 : .97),
              borderRadius: BorderRadius.circular(
                (tokens.controlRadius - 2).clamp(4.0, 20.0).toDouble(),
              ),
              border: Border.all(
                color:
                    dark &&
                        (tokens.style == UiStyle.cupertino ||
                            tokens.style == UiStyle.liquidGlass)
                    ? Colors.white.withValues(alpha: .16)
                    : scheme.onSurface.withValues(alpha: .08),
                width: tokens.borderWidth,
              ),
              boxShadow: tokens.flatSurfaces
                  ? null
                  : [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: .14),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
            ),
            child: Text(
              widget.label,
              textAlign: TextAlign.center,
              maxLines: 1,
              softWrap: false,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: scheme.onSurface,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
