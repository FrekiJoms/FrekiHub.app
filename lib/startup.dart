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
  static const _markAsset = 'assets/icons/app_mark.png';
  static const _settleCurve = Cubic(0.22, 1.0, 0.36, 1.0);

  late final entrance = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 850),
  );
  late final breath = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );
  late final mergedMotion = Listenable.merge([entrance, breath]);
  bool _startedEntrance = false;

  @override
  void initState() {
    super.initState();
    entrance.addStatusListener((status) {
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
      entrance.stop();
      breath.stop();
      entrance.value = 1.0;
      breath.value = 0.0;
      _startedEntrance = true;
      return;
    }
    if (!_startedEntrance) {
      _startedEntrance = true;
      entrance.forward(from: 0.0);
    } else if (entrance.isCompleted && !breath.isAnimating) {
      breath.repeat();
    } else if (!entrance.isCompleted && !entrance.isAnimating) {
      entrance.forward();
    }
  }

  @override
  void dispose() {
    entrance.dispose();
    breath.dispose();
    super.dispose();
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
                      final t = entrance.value;
                      final eased = _settleCurve.transform(t);
                      final b = breath.value;
                      final breathWave = 0.5 - 0.5 * math.cos(b * math.pi * 2);

                      // Spring scale-in (0.86 -> 1.00) + calm Glass Breath (0.98 <-> 1.02).
                      final enterScale = 0.86 + 0.14 * eased;
                      final idleScale = t >= 1.0
                          ? 0.98 + 0.04 * breathWave
                          : 1.0;
                      final riseY = 6.0 * (1.0 - eased);
                      final sweepActive = t >= 1.0 && b > 0.0 && b < 0.6;
                      final sweepOffset = sweepActive
                          ? -1.6 + 3.2 * (b / 0.6)
                          : -2.0;

                      final haloOpacity = t < 1.0
                          ? 0.28 * eased
                          : 0.18 + 0.24 * breathWave;

                      return Stack(
                        alignment: Alignment.center,
                        clipBehavior: Clip.none,
                        children: [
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
                          Transform.translate(
                            offset: Offset(0, riseY),
                            child: Transform.scale(
                              scale: enterScale * idleScale,
                              child: Opacity(
                                opacity: eased.clamp(0.0, 1.0),
                                child: SizedBox.square(
                                  dimension: boxSize,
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
                                            _markAsset,
                                            fit: BoxFit.cover,
                                            filterQuality: FilterQuality.high,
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
                                          DecoratedBox(
                                            decoration: BoxDecoration(
                                              borderRadius: squircleRadius,
                                              border: Border.all(
                                                color: Colors.white.withValues(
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
