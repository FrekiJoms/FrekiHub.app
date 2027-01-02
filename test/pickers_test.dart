import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freki_hub/design.dart';
import 'package:freki_hub/screens.dart';

Widget _harness({
  required bool reduced,
  required Widget Function(BuildContext context) builder,
  double textScale = 1.3,
}) => MaterialApp(
  theme: Design.theme(reduced),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(
      disableAnimations: reduced,
      textScaler: TextScaler.linear(textScale),
    ),
    child: child!,
  ),
  home: Scaffold(body: Builder(builder: builder)),
);

void main() {
  for (final reduced in [false, true]) {
    testWidgets(
      'Half-radial date, time, and combined pickers fit 320x720@1.3x; reduced=$reduced',
      (tester) async {
        tester.view.physicalSize = const Size(320, 720);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        DateTime? chosenDate;
        TimeOfDay? chosenTime;
        DateTime? chosenCombined;

        await tester.pumpWidget(
          _harness(
            reduced: reduced,
            builder: (context) => Column(
              children: [
                TextButton(
                  onPressed: () async {
                    chosenDate = await showWheelDatePicker(
                      context: context,
                      initialDate: DateTime(2001, 5, 10),
                      firstDate: DateTime(2000),
                      lastDate: DateTime(2100),
                    );
                  },
                  child: const Text('Date'),
                ),
                TextButton(
                  onPressed: () async {
                    final now = TimeOfDay.now();
                    chosenTime = await showWheelTimePicker(
                      context: context,
                      initialTime: TimeOfDay(
                        hour: (now.hour + 3) % 24,
                        minute: (now.minute + 17) % 60,
                      ),
                    );
                  },
                  child: const Text('Time'),
                ),
                TextButton(
                  onPressed: () async {
                    chosenCombined = await showRadialDateTimePicker(
                      context: context,
                      initialDateTime: DateTime(2025, 6, 15, 9, 30),
                      firstDate: DateTime(2000),
                      lastDate: DateTime(2100),
                    );
                  },
                  child: const Text('Combined'),
                ),
              ],
            ),
          ),
        );

        // Date-only left half-radial
        await tester.tap(find.text('Date'));
        await tester.pumpAndSettle();
        expect(find.text('Select date'), findsOneWidget);
        expect(find.byKey(const ValueKey('radial-year-hub')), findsOneWidget);
        expect(find.byKey(const ValueKey('radial-ampm-hub')), findsNothing);
        final now = DateTime.now();
        await tester.tap(find.byTooltip('Jump to today'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('radial-picker-save')));
        await tester.pumpAndSettle();
        expect(chosenDate, DateUtils.dateOnly(now));

        // Time-only right half-radial + soft AM/PM toggle
        final initialTime = TimeOfDay(
          hour: (TimeOfDay.now().hour + 3) % 24,
          minute: (TimeOfDay.now().minute + 17) % 60,
        );
        final expectedFlippedHour = (initialTime.hour + 12) % 24;
        await tester.tap(find.text('Time'));
        await tester.pumpAndSettle();
        expect(find.text('Select time'), findsOneWidget);
        expect(find.byKey(const ValueKey('radial-ampm-hub')), findsOneWidget);
        expect(find.byKey(const ValueKey('radial-year-hub')), findsNothing);
        await tester.tap(find.byKey(const ValueKey('radial-ampm-hub')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('radial-picker-save')));
        await tester.pumpAndSettle();
        expect(
          chosenTime,
          TimeOfDay(hour: expectedFlippedHour, minute: initialTime.minute),
        );

        // Time-only Jump to current time
        await tester.tap(find.text('Time'));
        await tester.pumpAndSettle();
        final currentTime = TimeOfDay.now();
        await tester.tap(find.byTooltip('Jump to current time'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('radial-picker-save')));
        await tester.pumpAndSettle();
        expect(chosenTime, currentTime);

        // Combined dual half-radial (Date left + Time right) + live seconds
        await tester.tap(find.text('Combined'));
        await tester.pumpAndSettle();
        expect(find.text('Select date & time'), findsOneWidget);
        expect(find.byKey(const ValueKey('radial-year-hub')), findsOneWidget);
        expect(find.byKey(const ValueKey('radial-ampm-hub')), findsOneWidget);
        final beforeSave = DateTime.now();
        await tester.tap(find.byTooltip('Jump to now'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('radial-picker-save')));
        await tester.pumpAndSettle();
        expect(chosenCombined, isNotNull);
        expect(chosenCombined!.year, beforeSave.year);
        expect(chosenCombined!.month, beforeSave.month);
        expect(chosenCombined!.day, beforeSave.day);
        expect(chosenCombined!.second, inInclusiveRange(0, 59));

        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets(
    'Year hub clamps leap days, hides Jump to today out of bounds, and Cancel returns null',
    (tester) async {
      final handle = tester.ensureSemantics();
      DateTime? result;
      await tester.pumpWidget(
        _harness(
          reduced: true,
          textScale: 1.0,
          builder: (context) => TextButton(
            onPressed: () async {
              result = await showWheelDatePicker(
                context: context,
                initialDate: DateTime(2024, 2, 29),
                firstDate: DateTime(2023, 1, 1),
                lastDate: DateTime(2025, 3, 1),
              );
            },
            child: const Text('Date'),
          ),
        ),
      );

      await tester.tap(find.text('Date'));
      await tester.pumpAndSettle();

      // Current date (2027) is outside [2023, 2025-03-01], so Jump to today is hidden.
      expect(find.byTooltip('Jump to today'), findsNothing);

      // Open Year radial from hub and decrease 2024 -> 2023.
      await tester.tap(find.byKey(const ValueKey('radial-year-hub')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('radial-year-ring')), findsOneWidget);
      tester.semantics.performAction(
        find.semantics.byLabel('Year wheel'),
        SemanticsAction.decrease,
      );
      await tester.pumpAndSettle();

      // Saving from year mode commits centered year and clamps Feb 29 -> Feb 28.
      await tester.tap(find.byKey(const ValueKey('radial-picker-save')));
      await tester.pumpAndSettle();
      expect(result, DateTime(2023, 2, 28));

      // Cancel stays local and returns null.
      result = DateTime(2024, 1, 1);
      await tester.tap(find.text('Date'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('radial-picker-cancel')));
      await tester.pumpAndSettle();
      expect(result, isNull);

      expect(tester.takeException(), isNull);
      handle.dispose();
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'Save with no changes toasts; unsaved pill stays visible and Cancel prompts discard',
    (tester) async {
      TimeOfDay? result = const TimeOfDay(hour: 9, minute: 15);
      await tester.pumpWidget(
        _harness(
          reduced: true,
          textScale: 1.0,
          builder: (context) => TextButton(
            onPressed: () async {
              result = await showWheelTimePicker(
                context: context,
                initialTime: const TimeOfDay(hour: 9, minute: 15),
              );
            },
            child: const Text('Open time'),
          ),
        ),
      );

      await tester.tap(find.text('Open time'));
      await tester.pumpAndSettle();
      expect(find.text('Changes not saved'), findsNothing);

      // Tapping Save without edits keeps the picker open and shows toast.
      await tester.tap(find.byKey(const ValueKey('radial-picker-save')));
      await tester.pumpAndSettle();
      expect(find.text('No changes are made yet'), findsOneWidget);
      expect(find.text('Select time'), findsOneWidget);
      await tester.tap(find.byTooltip('Dismiss message'));
      await tester.pumpAndSettle();

      // Making an edit shows persistent "Changes not saved" pill.
      await tester.tap(find.byKey(const ValueKey('radial-ampm-hub')));
      await tester.pumpAndSettle();
      expect(find.text('Changes not saved'), findsOneWidget);

      // Reverting hides the pill again.
      await tester.tap(find.byKey(const ValueKey('radial-ampm-hub')));
      await tester.pumpAndSettle();
      expect(find.text('Changes not saved'), findsNothing);

      // Edit again and tap Cancel -> discard confirmation appears.
      await tester.tap(find.byKey(const ValueKey('radial-ampm-hub')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('radial-picker-cancel')));
      await tester.pumpAndSettle();
      expect(
        find.text('Are you sure you want to discard changes?'),
        findsOneWidget,
      );

      // Keeping edits stays inside the picker.
      await tester.tap(find.text('Cancel').last);
      await tester.pumpAndSettle();
      expect(find.text('Select time'), findsOneWidget);
      expect(find.text('Changes not saved'), findsOneWidget);

      // Confirming Discard closes and returns null.
      await tester.tap(find.byKey(const ValueKey('radial-picker-cancel')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();
      expect(result, isNull);
      expect(find.text('Select time'), findsNothing);

      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'Tapping ring numbers scrolls to clicked value without closing picker',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      DateTime? pickedDate;
      TimeOfDay? pickedTime;
      await tester.pumpWidget(
        _harness(
          reduced: true,
          textScale: 1.0,
          builder: (context) => Column(
            children: [
              TextButton(
                onPressed: () async {
                  pickedTime = await showWheelTimePicker(
                    context: context,
                    initialTime: const TimeOfDay(hour: 9, minute: 15),
                  );
                },
                child: const Text('Pick time'),
              ),
              TextButton(
                onPressed: () async {
                  pickedDate = await showWheelDatePicker(
                    context: context,
                    initialDate: DateTime(2026, 5, 10),
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2030),
                  );
                },
                child: const Text('Pick date'),
              ),
            ],
          ),
        ),
      );

      // Time-only: tap +1 slot on hour arc (9 -> 10) and +1 slot on minute arc (15 -> 16).
      await tester.tap(find.text('Pick time'));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(214, 532));
      await tester.pumpAndSettle();
      expect(find.text('Select time'), findsOneWidget);
      expect(find.text('10:15 AM'), findsOneWidget);

      await tester.tapAt(const Offset(268, 512));
      await tester.pumpAndSettle();
      expect(find.text('Select time'), findsOneWidget);
      expect(find.text('10:16 AM'), findsOneWidget);

      // Tapping open backdrop prompts discard instead of silently dropping changes.
      await tester.tapAt(const Offset(24, 480));
      await tester.pumpAndSettle();
      expect(
        find.text('Are you sure you want to discard changes?'),
        findsOneWidget,
      );
      await tester.tap(find.text('Cancel').last);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('radial-picker-save')));
      await tester.pumpAndSettle();
      expect(pickedTime, const TimeOfDay(hour: 10, minute: 16));

      // Date-only: tap +1 slot on month arc (May -> Jun) and +1 slot on day arc (10 -> 11).
      await tester.tap(find.text('Pick date'));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(146, 532));
      await tester.pumpAndSettle();
      expect(find.text('Select date'), findsOneWidget);
      expect(find.textContaining('Jun 2026'), findsOneWidget);

      await tester.tapAt(const Offset(92, 512));
      await tester.pumpAndSettle();
      expect(find.text('Select date'), findsOneWidget);
      expect(find.textContaining('11 Jun 2026'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('radial-picker-save')));
      await tester.pumpAndSettle();
      expect(pickedDate, DateTime(2026, 6, 11));

      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
