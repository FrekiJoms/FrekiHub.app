import 'package:flutter_test/flutter_test.dart';
import 'package:freki_hub/design.dart';
import 'package:material_ui/material_ui.dart';

ElasticPillPainter _findPainter(WidgetTester tester, {Key? key}) {
  final finder = key != null
      ? find.byKey(key)
      : find.byKey(const ValueKey('elastic-pill-paint'));
  final customPaint = tester.widget<CustomPaint>(finder);
  return customPaint.painter! as ElasticPillPainter;
}

void main() {
  testWidgets(
    'ElasticSegmentedTrack stretches mid-flight, overshoots, and settles cleanly',
    (tester) async {
      var selected = 0;
      late StateSetter update;
      await tester.pumpWidget(
        MaterialApp(
          theme: Design.theme(false),
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 400,
                height: 36,
                child: StatefulBuilder(
                  builder: (context, setState) {
                    update = setState;
                    return ElasticSegmentedTrack(
                      count: 4,
                      index: selected,
                      radius: 9,
                      color: Theme.of(context).colorScheme.primary,
                      child: const Row(
                        children: [
                          Expanded(child: SizedBox.expand()),
                          Expanded(child: SizedBox.expand()),
                          Expanded(child: SizedBox.expand()),
                          Expanded(child: SizedBox.expand()),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      final painter = _findPainter(tester);
      final engine = painter.engine;
      expect(engine.visualBounds.left, closeTo(0, 0.01));
      expect(engine.visualBounds.right, closeTo(100, 0.01));

      update(() => selected = 2);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 90));
      final midBounds = engine.visualBounds;
      expect(midBounds.right - midBounds.left, greaterThan(115));

      var sawOvershoot = false;
      for (var i = 0; i < 16; i++) {
        await tester.pump(const Duration(milliseconds: 20));
        if (engine.visualBounds.right > 300.5) {
          sawOvershoot = true;
          break;
        }
      }
      expect(sawOvershoot, isTrue);

      await tester.pumpAndSettle();
      expect(engine.isAnimating, isFalse);
      expect(engine.visualBounds.left, closeTo(200, 0.1));
      expect(engine.visualBounds.right, closeTo(300, 0.1));
    },
  );

  testWidgets(
    'ElasticSegmentedTrack redirects smoothly on rapid mid-flight taps without resetting',
    (tester) async {
      var selected = 0;
      late StateSetter update;
      await tester.pumpWidget(
        MaterialApp(
          theme: Design.theme(false),
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 400,
                height: 36,
                child: StatefulBuilder(
                  builder: (context, setState) {
                    update = setState;
                    return ElasticSegmentedTrack(
                      count: 4,
                      index: selected,
                      radius: 9,
                      color: Theme.of(context).colorScheme.primary,
                      child: const Row(
                        children: [
                          Expanded(child: SizedBox.expand()),
                          Expanded(child: SizedBox.expand()),
                          Expanded(child: SizedBox.expand()),
                          Expanded(child: SizedBox.expand()),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      final engine = _findPainter(tester).engine;

      update(() => selected = 3);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      final beforeRedirect = engine.visualBounds;
      expect(beforeRedirect.right, greaterThan(120));
      expect(beforeRedirect.right, lessThan(400));

      update(() => selected = 1);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      final afterRedirect = engine.visualBounds;
      expect((afterRedirect.left - beforeRedirect.left).abs(), lessThan(40));
      expect((afterRedirect.right - beforeRedirect.right).abs(), lessThan(40));
      expect(engine.targetLeft, closeTo(100, 0.1));
      expect(engine.targetRight, closeTo(200, 0.1));

      await tester.pumpAndSettle();
      expect(engine.isAnimating, isFalse);
      expect(engine.visualBounds.left, closeTo(100, 0.1));
      expect(engine.visualBounds.right, closeTo(200, 0.1));
    },
  );

  testWidgets('ElasticSegmentedTrack recalculates pill bounds on resize', (
    tester,
  ) async {
    var width = 320.0;
    late StateSetter update;
    await tester.pumpWidget(
      MaterialApp(
        theme: Design.theme(false),
        home: Scaffold(
          body: Center(
            child: StatefulBuilder(
              builder: (context, setState) {
                update = setState;
                return SizedBox(
                  width: width,
                  height: 36,
                  child: ElasticSegmentedTrack(
                    count: 4,
                    index: 2,
                    radius: 9,
                    color: Theme.of(context).colorScheme.primary,
                    child: const Row(
                      children: [
                        Expanded(child: SizedBox.expand()),
                        Expanded(child: SizedBox.expand()),
                        Expanded(child: SizedBox.expand()),
                        Expanded(child: SizedBox.expand()),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    final engine = _findPainter(tester).engine;
    expect(engine.visualBounds.left, closeTo(160, 0.1));
    expect(engine.visualBounds.right, closeTo(240, 0.1));

    update(() => width = 440);
    await tester.pump();
    expect(engine.visualBounds.left, closeTo(220, 0.1));
    expect(engine.visualBounds.right, closeTo(330, 0.1));
  });

  testWidgets(
    'ElasticSegmentedTrack snaps immediately when reduced motion is enabled',
    (tester) async {
      var selected = 0;
      late StateSetter update;
      await tester.pumpWidget(
        MaterialApp(
          theme: Design.theme(false),
          home: MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 400,
                  height: 36,
                  child: StatefulBuilder(
                    builder: (context, setState) {
                      update = setState;
                      return ElasticSegmentedTrack(
                        count: 4,
                        index: selected,
                        radius: 9,
                        color: Theme.of(context).colorScheme.primary,
                        child: const Row(
                          children: [
                            Expanded(child: SizedBox.expand()),
                            Expanded(child: SizedBox.expand()),
                            Expanded(child: SizedBox.expand()),
                            Expanded(child: SizedBox.expand()),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      final engine = _findPainter(tester).engine;

      update(() => selected = 3);
      await tester.pump();
      expect(engine.isAnimating, isFalse);
      expect(engine.visualBounds.left, closeTo(300, 0.1));
      expect(engine.visualBounds.right, closeTo(400, 0.1));
    },
  );

  testWidgets(
    'PillNavigation animates elastically in both pill and underline styles',
    (tester) async {
      for (final style in [UiStyle.cupertino, UiStyle.obsidian]) {
        var index = 0;
        late StateSetter update;
        await tester.pumpWidget(
          MaterialApp(
            theme: Design.theme(false, style: style),
            home: Scaffold(
              body: Center(
                child: StatefulBuilder(
                  builder: (context, setState) {
                    update = setState;
                    return PillNavigation(
                      index: index,
                      onChanged: (next) => setState(() => index = next),
                      onQuickAdd: (_) {},
                    );
                  },
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final painter = _findPainter(
          tester,
          key: const ValueKey('pill-nav-indicator'),
        );
        final engine = painter.engine;
        final restingWidth =
            engine.visualBounds.right - engine.visualBounds.left;

        update(() => index = 3);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 90));
        final midWidth = engine.visualBounds.right - engine.visualBounds.left;
        expect(midWidth, greaterThan(restingWidth + 10));

        await tester.pumpAndSettle();
        expect(engine.isAnimating, isFalse);
        final settledWidth =
            engine.visualBounds.right - engine.visualBounds.left;
        expect(settledWidth, closeTo(restingWidth, 0.5));
      }
    },
  );

  testWidgets(
    'ElasticMeasuredTabs measures variable-width tabs and animates elastically',
    (tester) async {
      var index = 0;
      late StateSetter update;
      const labels = ['All', 'Conditions', 'Targets'];
      await tester.pumpWidget(
        MaterialApp(
          theme: Design.theme(false),
          home: Scaffold(
            body: Center(
              child: StatefulBuilder(
                builder: (context, setState) {
                  update = setState;
                  return ElasticMeasuredTabs(
                    labels: labels,
                    index: index,
                    onChanged: (next) => setState(() => index = next),
                  );
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final engine = _findPainter(tester).engine;
      final initialWidth = engine.visualBounds.right - engine.visualBounds.left;

      update(() => index = 1);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 90));
      final midBounds = engine.visualBounds;
      expect(midBounds.right - midBounds.left, greaterThan(initialWidth));

      await tester.pumpAndSettle();
      expect(engine.isAnimating, isFalse);
      final conditionsWidth =
          engine.visualBounds.right - engine.visualBounds.left;
      expect(conditionsWidth, greaterThan(initialWidth));
    },
  );
}
