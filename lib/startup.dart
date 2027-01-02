import 'dart:async';
import 'dart:developer';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import 'design.dart';

Future<bool> prepareGraphics(
  Future<void> Function() initialize, {
  Duration timeout = const Duration(seconds: 6),
}) async {
  try {
    await initialize().timeout(timeout);
    return true;
  } catch (error, stack) {
    log(
      'Graphics unavailable; using the solid interface.',
      name: 'FrekiHub.startup',
      error: error,
      stackTrace: stack,
    );
    return false;
  }
}

final graphicsProvider = FutureProvider<bool>((ref) async {
  // Show the lightweight first frame before loading glass shaders. The database
  // opens concurrently through dataProvider; neither needs a splash delay.
  final task = TimelineTask()..start('FrekiHub.prepareGraphics');
  try {
    return await prepareGraphics(() async {
      await WidgetsBinding.instance.endOfFrame;
      await LiquidGlassWidgets.initialize(
        enablePerformanceMonitor: false,
        warmUpMode: GlassWarmUpMode.never,
      );
    });
  } finally {
    task.finish();
  }
});

class StartupLoading extends StatefulWidget {
  final String stage;
  final bool failed;
  final VoidCallback? onRetry;
  const StartupLoading({
    super.key,
    required this.stage,
    this.failed = false,
    this.onRetry,
  });
  @override
  State<StartupLoading> createState() => _StartupLoadingState();
}

class _StartupLoadingState extends State<StartupLoading>
    with TickerProviderStateMixin {
  static const _prismAsset = 'assets/icons/app_prism.png';
  static const _settleCurve = Cubic(0.22, 1.0, 0.36, 1.0);

  late final assemble = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1150),
  );
  late final breath = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );
  late final mergedMotion = Listenable.merge([assemble, breath]);
  bool _startedAssemble = false;

  @override
  void initState() {
    super.initState();
    assemble.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        if (!widget.failed && !MediaQuery.disableAnimationsOf(context)) {
          if (!breath.isAnimating) breath.repeat();
        }
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    syncMotion();
  }

  @override
  void didUpdateWidget(StartupLoading oldWidget) {
    super.didUpdateWidget(oldWidget);
    syncMotion();
  }

  void syncMotion() {
    if (widget.failed || MediaQuery.disableAnimationsOf(context)) {
      assemble.stop();
      breath.stop();
      assemble.value = 1.0;
      breath.value = 0.0;
      _startedAssemble = true;
      return;
    }
    if (!_startedAssemble) {
      _startedAssemble = true;
      assemble.forward(from: 0.0);
    } else if (assemble.isCompleted && !breath.isAnimating) {
      breath.repeat();
    } else if (!assemble.isCompleted && !assemble.isAnimating) {
      assemble.forward();
    }
  }

  @override
  void dispose() {
    assemble.dispose();
    breath.dispose();
    super.dispose();
  }

  static double _segment(double t, double start, double end) {
    if (t <= start) return 0.0;
    if (t >= end) return 1.0;
    return (t - start) / (end - start);
  }

  @override
  Widget build(BuildContext c) {
    final theme = Theme.of(c);
    final colors = theme.colorScheme;
    final tokens = theme.extension<AppStyleTokens>();
    final primaryAccent = tokens?.heroAccent ?? const Color(0xff10b981);
    final secondaryAccent = tokens?.style == UiStyle.atelier
        ? const Color(0xfff59e0b)
        : const Color(0xff38bdf8);

    const boxSize = 104.0;
    final squircleRadius = BorderRadius.circular(26);
    const directions = [
      (start: 0.00, end: 0.65, offset: Offset(0, -26)),
      (start: 0.10, end: 0.75, offset: Offset(26, 0)),
      (start: 0.20, end: 0.85, offset: Offset(0, 26)),
      (start: 0.30, end: 0.95, offset: Offset(-26, 0)),
    ];

    return SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              RepaintBoundary(
                child: SizedBox.square(
                  dimension: 156,
                  child: AnimatedBuilder(
                    animation: mergedMotion,
                    builder: (context, _) {
                      final t = assemble.value;
                      final b = breath.value;
                      final breathWave = 0.5 - 0.5 * math.cos(b * math.pi * 2);

                      // Subtle settle lock-in beat (1.035 -> 1.00) + calm Glass Breath scale.
                      final lockPulse = t >= 0.78
                          ? 1.0 +
                                0.035 *
                                    math.sin(_segment(t, 0.78, 1.0) * math.pi)
                          : 1.0;
                      final idleScale = t >= 1.0
                          ? 0.985 + 0.03 * breathWave
                          : 1.0;
                      final fullOpacity = _segment(t, 0.85, 1.0);
                      final coreFlash = t >= 0.72 && t < 1.0
                          ? math.sin(_segment(t, 0.72, 1.0) * math.pi)
                          : 0.0;
                      final sweepActive = t >= 1.0 && b > 0.0 && b < 0.6;
                      final sweepOffset = sweepActive
                          ? -1.6 + 3.2 * (b / 0.6)
                          : -2.0;

                      final haloOpacity = t < 0.7
                          ? 0.10 * t
                          : (0.18 + 0.24 * breathWave) *
                                _segment(t, 0.65, 1.0).clamp(0.3, 1.0);

                      return Stack(
                        alignment: Alignment.center,
                        clipBehavior: Clip.none,
                        children: [
                          // Ambient Glass Breath radial halo.
                          Positioned.fill(
                            child: CustomPaint(
                              painter: _HaloPainter(
                                primary: primaryAccent,
                                secondary: secondaryAccent,
                                strength: haloOpacity,
                                pulse: breathWave,
                              ),
                            ),
                          ),
                          Transform.scale(
                            scale: lockPulse * idleScale,
                            child: SizedBox.square(
                              dimension: boxSize,
                              child: Stack(
                                fit: StackFit.expand,
                                clipBehavior: Clip.none,
                                children: [
                                  // 4-side converging diagonal wedge shards of the exact prism image.
                                  if (t < 1.0)
                                    for (var i = 0; i < 4; i++)
                                      Builder(
                                        builder: (_) {
                                          final dir = directions[i];
                                          final raw = _segment(
                                            t,
                                            dir.start,
                                            dir.end,
                                          );
                                          final eased = _settleCurve.transform(
                                            raw,
                                          );
                                          if (eased <= 0.01) {
                                            return const SizedBox.shrink();
                                          }
                                          final inv = 1.0 - eased;
                                          return Transform.translate(
                                            offset: dir.offset * inv,
                                            child: Transform.scale(
                                              scale: 0.88 + 0.12 * eased,
                                              child: Opacity(
                                                opacity: eased.clamp(0.0, 1.0),
                                                child: ClipRRect(
                                                  borderRadius: squircleRadius,
                                                  child: ClipPath(
                                                    clipper:
                                                        _PrismQuadrantClipper(
                                                          i,
                                                        ),
                                                    child: Image.asset(
                                                      _prismAsset,
                                                      fit: BoxFit.cover,
                                                      filterQuality:
                                                          FilterQuality.high,
                                                      gaplessPlayback: true,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          );
                                        },
                                      ),
                                  // Seamless unclipped full 3D glass prism crossfade on lock-in.
                                  if (fullOpacity > 0.0)
                                    Opacity(
                                      opacity: fullOpacity,
                                      child: DecoratedBox(
                                        decoration: BoxDecoration(
                                          borderRadius: squircleRadius,
                                          boxShadow: [
                                            BoxShadow(
                                              color: Colors.black.withValues(
                                                alpha: 0.45,
                                              ),
                                              blurRadius: 24,
                                              offset: const Offset(0, 10),
                                            ),
                                          ],
                                        ),
                                        child: ClipRRect(
                                          borderRadius: squircleRadius,
                                          child: Stack(
                                            fit: StackFit.expand,
                                            children: [
                                              Image.asset(
                                                _prismAsset,
                                                fit: BoxFit.cover,
                                                filterQuality:
                                                    FilterQuality.high,
                                                gaplessPlayback: true,
                                              ),
                                              if (sweepActive)
                                                IgnorePointer(
                                                  child: FractionalTranslation(
                                                    translation: Offset(
                                                      sweepOffset,
                                                      0,
                                                    ),
                                                    child: Transform.rotate(
                                                      angle: -0.42,
                                                      child: Container(
                                                        decoration: BoxDecoration(
                                                          gradient: LinearGradient(
                                                            colors: [
                                                              Colors.white
                                                                  .withValues(
                                                                    alpha: 0.0,
                                                                  ),
                                                              Colors.white
                                                                  .withValues(
                                                                    alpha: 0.28,
                                                                  ),
                                                              Colors.white
                                                                  .withValues(
                                                                    alpha: 0.0,
                                                                  ),
                                                            ],
                                                            stops: const [
                                                              0.32,
                                                              0.50,
                                                              0.68,
                                                            ],
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              // Crisp glass hairline border.
                                              DecoratedBox(
                                                decoration: BoxDecoration(
                                                  borderRadius: squircleRadius,
                                                  border: Border.all(
                                                    color: Colors.white
                                                        .withValues(
                                                          alpha: 0.14,
                                                        ),
                                                    width: 1,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  // Central emerald-cyan nexus flash right as the 4th wedge locks in.
                                  if (coreFlash > 0.01)
                                    IgnorePointer(
                                      child: DecoratedBox(
                                        decoration: BoxDecoration(
                                          borderRadius: squircleRadius,
                                          gradient: RadialGradient(
                                            colors: [
                                              const Color(
                                                0xffecfdf5,
                                              ).withValues(
                                                alpha: 0.72 * coreFlash,
                                              ),
                                              primaryAccent.withValues(
                                                alpha: 0.42 * coreFlash,
                                              ),
                                              secondaryAccent.withValues(
                                                alpha: 0.18 * coreFlash,
                                              ),
                                              Colors.transparent,
                                            ],
                                            stops: const [0.0, 0.20, 0.45, 0.8],
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'FrekiHub',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  letterSpacing: tokens?.titleTracking ?? -0.2,
                ),
              ),
              const SizedBox(height: 10),
              Semantics(
                liveRegion: true,
                child: AnimatedSwitcher(
                  duration: Motion.duration(c, 150),
                  child: Text(
                    widget.stage,
                    key: ValueKey(widget.stage),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: colors.onSurfaceVariant),
                  ),
                ),
              ),
              if (widget.failed)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: TextButton(
                    onPressed: widget.onRetry,
                    child: const Text('Retry'),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Slices a square icon box along its two diagonals into 4 triangular wedges:
/// 0 = North, 1 = East, 2 = South, 3 = West.
class _PrismQuadrantClipper extends CustomClipper<Path> {
  final int index;
  const _PrismQuadrantClipper(this.index);

  @override
  Path getClip(Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w / 2;
    final cy = h / 2;
    final path = Path();
    switch (index) {
      case 0: // North
        path
          ..moveTo(0, 0)
          ..lineTo(w, 0)
          ..lineTo(cx, cy);
      case 1: // East
        path
          ..moveTo(w, 0)
          ..lineTo(w, h)
          ..lineTo(cx, cy);
      case 2: // South
        path
          ..moveTo(w, h)
          ..lineTo(0, h)
          ..lineTo(cx, cy);
      default: // West
        path
          ..moveTo(0, h)
          ..lineTo(0, 0)
          ..lineTo(cx, cy);
    }
    return path..close();
  }

  @override
  bool shouldReclip(_PrismQuadrantClipper oldClipper) =>
      oldClipper.index != index;
}

class _HaloPainter extends CustomPainter {
  final Color primary;
  final Color secondary;
  final double strength;
  final double pulse;

  const _HaloPainter({
    required this.primary,
    required this.secondary,
    required this.strength,
    required this.pulse,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (strength <= 0.005) return;
    final center = size.center(Offset.zero);
    final radius = size.shortestSide * (0.44 + 0.06 * pulse);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = RadialGradient(
          colors: [
            primary.withValues(alpha: strength),
            secondary.withValues(alpha: strength * 0.45),
            Colors.transparent,
          ],
          stops: const [0.0, 0.45, 1.0],
        ).createShader(Rect.fromCircle(center: center, radius: radius)),
    );
  }

  @override
  bool shouldRepaint(_HaloPainter old) =>
      old.strength != strength ||
      old.pulse != pulse ||
      old.primary != primary ||
      old.secondary != secondary;
}

class StartupIntro extends StatefulWidget {
  final Widget child;
  const StartupIntro({super.key, required this.child});
  @override
  State<StartupIntro> createState() => _StartupIntroState();
}

class _StartupIntroState extends State<StartupIntro>
    with SingleTickerProviderStateMixin {
  late final intro = AnimationController(vsync: this);
  late final curve = CurvedAnimation(parent: intro, curve: Motion.curve);
  bool started = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      intro.value = 1;
    } else if (!started) {
      intro.duration = Motion.duration(context, 400);
      intro.forward();
    }
    started = true;
  }

  @override
  void dispose() {
    curve.dispose();
    intro.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) => AnimatedBuilder(
    animation: curve,
    child: widget.child,
    builder: (c, child) => Transform.translate(
      offset: Offset(0, 8 * (1 - curve.value)),
      child: FadeTransition(opacity: curve, child: child),
    ),
  );
}
