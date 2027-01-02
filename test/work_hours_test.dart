import 'dart:convert';

import 'package:flutter/semantics.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:freki_hub/data.dart';
import 'package:freki_hub/design.dart';
import 'package:freki_hub/rule_language.dart';
import 'package:freki_hub/screens.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

const hour = Duration.millisecondsPerHour;
const minute = Duration.millisecondsPerMinute;

Session shift(String id, int start, int end, {int day = 7}) {
  final from = DateTime(2026, 12, day, start ~/ 60, start % 60);
  final until = DateTime(2026, 12, day, end ~/ 60, end % 60);
  return Session(
    id: id,
    kind: 'Work',
    day: dayKey(from),
    note: '',
    started: from.millisecondsSinceEpoch,
    ended: until.millisecondsSinceEpoch,
  );
}

void main() {
  testWidgets('reviews selected hours in the compact Sessions drawer', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final record = shift('late', 16 * 60, 18 * 60);
    final data = AppData([record], [], [], {});
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          dataProvider.overrideWith((ref) => Stream.value(data)),
        ],
        child: MaterialApp(
          theme: Design.theme(true),
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 720),
              textScaler: TextScaler.linear(1.3),
              disableAnimations: true,
            ),
            child: Scaffold(body: HistoryScreen(data: data)),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Overtime'), findsOneWidget);
    final overtime = find.text('2h credited · 2h overtime');
    expect(overtime, findsOneWidget);
    await tester.longPress(overtime);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Review hours'));
    await tester.pumpAndSettle();
    expect(find.text('Combined hours'), findsOneWidget);
    expect(find.text('Regular'), findsOneWidget);
    expect(find.text('Create overtime batch'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('opens Overtime and previews a saved window on a narrow screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final record = shift('holiday', 17 * 60, 19 * 60, day: 23);
    final dec24 = shift('dec24', 18 * 60, 20 * 60, day: 24);
    final data = (await tester.runAsync(() async {
      await db.into(db.sessions).insert(record);
      await db.into(db.sessions).insert(dec24);
      await db.pref('clockFormat', '12');
      await db.saveOvertimeDate(
        OvertimeDate(record.day, startMinute: 960, endMinute: 1232),
      );
      await db.saveOvertimeDate(OvertimeDate('2026-12-25'));
      return db.readAll();
    }))!;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: MaterialApp(
          theme: Design.theme(true),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: const TextScaler.linear(1.3),
              disableAnimations: true,
            ),
            child: child!,
          ),
          home: Scaffold(body: HistoryScreen(data: data)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Work');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Overtime'));
    await tester.pumpAndSettle();
    expect(find.text('Dates'), findsOneWidget);
    expect(find.text('Batches'), findsOneWidget);
    expect(find.text('Policy'), findsOneWidget);
    // Dates tab shows only sessions with overtime (dec25 holiday with 0 work is hidden).
    expect(find.text('2 sessions'), findsOneWidget);
    expect(find.textContaining('4:00 PM–8:32 PM window'), findsOneWidget);
    expect(find.text('2h OT'), findsNWidgets(2));
    expect(find.text('No recorded work'), findsNothing);
    expect(find.text('0m OT'), findsNothing);

    await tester.tap(find.text('Add date'));
    await tester.pumpAndSettle();
    expect(find.text('Pick any date'), findsOneWidget);
    // Existing OT sessions are shown ghosted and toast when tapped.
    await tester.tap(find.text('In Dates · 2h OT').first);
    await tester.pumpAndSettle();
    expect(find.text('Already shown in Overtime dates.'), findsOneWidget);
    await tester.tap(find.byTooltip('Dismiss message'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Pick any date'));
    await tester.pumpAndSettle();
    expect(find.text('Add overtime date'), findsOneWidget);
    expect(find.text('Choose date'), findsOneWidget);
    expect(find.text('Recorded work counts as overtime.'), findsOneWidget);
    await tester.tap(find.text('Time range'));
    await tester.pumpAndSettle();
    expect(find.text('Window length'), findsOneWidget);
    expect(find.text('1h'), findsOneWidget);
    // 1-tap quick duration chip updates window length without opening a wheel.
    await tester.tap(find.text('+2h'));
    await tester.pumpAndSettle();
    expect(find.text('2h'), findsOneWidget);
    await tester.tap(find.text('Ends'));
    await tester.pumpAndSettle();
    final semantics = tester.ensureSemantics();
    try {
      tester.semantics.performAction(
        find.semantics.byLabel('Minute'),
        SemanticsAction.increase,
      );
      await tester.pumpAndSettle();
    } finally {
      semantics.dispose();
    }
    await tester.tap(find.byKey(const ValueKey('radial-picker-save')));
    await tester.pumpAndSettle();
    expect(find.text('2h 01m'), findsOneWidget);
    await tester.tap(find.text('Save date'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();
    final updated = await tester.runAsync(db.readAll);
    expect(updated!.workPolicy.overtimeDates, hasLength(3));
    await tester.tap(find.byTooltip('Dismiss message'));
    await tester.pumpAndSettle();

    // Edit the existing Dec 23 OT session's rule directly from Dates tab.
    await tester.ensureVisible(find.textContaining('4:00 PM–8:32 PM window'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('4:00 PM–8:32 PM window'));
    await tester.pumpAndSettle();
    expect(find.text('Edit overtime date'), findsOneWidget);
    await tester.tap(find.text('All day'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save date'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();
    final afterEdit = await tester.runAsync(db.readAll);
    expect(afterEdit!.workPolicy.overtimeDates[record.day]?.allDay, isTrue);
    expect(find.text('All-day OT'), findsOneWidget);
    await tester.tap(find.byTooltip('Dismiss message'));
    await tester.pumpAndSettle();

    // Remove the edited rule via pinned footer button + confirmation.
    await tester.ensureVisible(find.text('All-day OT'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('All-day OT'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Remove date'));
    await tester.pumpAndSettle();
    expect(find.text('Remove overtime date?'), findsOneWidget);
    await tester.tap(find.text('Remove'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();
    final afterRemove = await tester.runAsync(db.readAll);
    expect(afterRemove!.workPolicy.overtimeDates, hasLength(2));

    await tester.tap(find.byTooltip('Dismiss message'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Back to Sessions'));
    await tester.pumpAndSettle();
    expect(find.text('TIME & FOCUS LEDGER'), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      'Work',
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
  });

  testWidgets(
    'saves a future holiday without sessions and preserves rate currency',
    (tester) async {
      tester.view.physicalSize = const Size(320, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final data = (await tester.runAsync(() async {
        await db.pref('currency', 'JPY');
        await db.saveWorkPolicy(
          const WorkPolicy(hourlyRate: 20001, hourlyRateCurrency: 'USD'),
        );
        return db.readAll();
      }))!;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [databaseProvider.overrideWithValue(db)],
          child: MaterialApp(
            theme: Design.theme(true),
            home: Scaffold(body: HistoryScreen(data: data)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Overtime'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add date'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pick any date'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Choose date'));
      await tester.pumpAndSettle();
      final int nextYear;
      final semantics = tester.ensureSemantics();
      try {
        await tester.tap(find.byKey(const ValueKey('radial-year-hub')));
        await tester.pumpAndSettle();
        final yearNode = find.semantics.byLabel('Year wheel');
        nextYear =
            int.parse(
              tester
                  .getSemantics(find.byKey(const ValueKey('radial-year-ring')))
                  .value,
            ) +
            1;
        tester.semantics.performAction(yearNode, SemanticsAction.increase);
        await tester.pumpAndSettle();
      } finally {
        semantics.dispose();
      }
      await tester.tap(find.byKey(const ValueKey('radial-picker-save')));
      await tester.pumpAndSettle();
      expect(find.text('Preview · 0m OT'), findsOneWidget);
      await tester.tap(find.text('Save date'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
      final saved = (await tester.runAsync(db.readAll))!;
      expect(
        saved.workPolicy.overtimeDates.values.single.day,
        startsWith('$nextYear-'),
      );
      expect(saved.workPolicy.overtimeDates.values.single.allDay, isTrue);
      expect(
        saved.overtimeForDate(saved.workPolicy.overtimeDates.keys.single),
        0,
      );
      expect(find.text('No recorded work'), findsNothing);
      await tester.tap(find.byTooltip('Dismiss message'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Policy'));
      await tester.pumpAndSettle();
      expect(find.text('Hourly rate · USD'), findsOneWidget);
      await tester.ensureVisible(find.text('Work only'));
      await tester.tap(find.text('Work only'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save policy'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
      final policy = (await tester.runAsync(db.readAll))!.workPolicy;
      expect(policy.eligibility, WorkEligibility.workOnly);
      expect(policy.hourlyRateCurrency, 'USD');
      expect(policy.hourlyRate, 20001);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
    },
  );

  test('hourly estimates stay inside the Finance amount limit', () {
    const policy = WorkPolicy(
      hourlyRate: maxMoneyMinor,
      hourlyRateCurrency: 'USD',
    );
    expect(policy.estimatedPay(hour), maxMoneyMinor);
    expect(policy.estimatedPay(hour + minute), 0);
  });

  testWidgets(
    'creates named batch with table format, green received receipt and hourly rate policy',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final otSession = shift('ot-1', 16 * 60, 18 * 60, day: 23);
      final data = (await tester.runAsync(() async {
        await db.into(db.sessions).insert(otSession);
        await db.pref('clockFormat', '12');
        await db.saveOvertimeDate(OvertimeDate('2026-12-25'));
        return db.readAll();
      }))!;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [databaseProvider.overrideWithValue(db)],
          child: MaterialApp(
            theme: Design.theme(true),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: true),
              child: child!,
            ),
            home: Scaffold(body: HistoryScreen(data: data)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Overtime'));
      await tester.pumpAndSettle();

      // Configure hourly rate and policy directly from Policy tab.
      await tester.tap(find.text('Policy'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '200');
      await tester.tap(find.text('7h'));
      await tester.tap(find.text('30m'));
      await tester.pump();
      await tester.tap(find.text('Save policy'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
      final afterPolicy = (await tester.runAsync(db.readAll))!;
      expect(afterPolicy.workPolicy.hourlyRate, 20000);
      expect(afterPolicy.workPolicy.hourlyRateCurrency, 'PHP');
      expect(afterPolicy.workPolicy.standard, 420);
      expect(afterPolicy.workPolicy.breakMinutes, 30);
      expect(afterPolicy.workPolicy.overtimeDates, hasLength(1));
      expect(
        RuleCatalog.snapshot(afterPolicy)['session.overtime_hourly_rate'],
        200.0,
      );
      await tester.tap(find.byTooltip('Dismiss message'));
      await tester.pumpAndSettle();

      // Create batch via the dedicated Create a Batch subpage.
      await tester.tap(find.text('Batches'));
      await tester.pumpAndSettle();
      expect(find.text('1 session · 2h ready to batch'), findsOneWidget);
      await tester.tap(find.text('Create a Batch'));
      await tester.pumpAndSettle();
      expect(find.text('Select visible'), findsOneWidget);
      await tester.tap(find.text('Select visible'));
      await tester.pumpAndSettle();
      expect(find.text('Estimated pay · ₱400.00'), findsOneWidget);
      await tester.tap(find.text('Create batch (1) · 2h OT'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
      expect(find.text('SAVED BATCHES'), findsOneWidget);
      expect(find.text('(1 session)'), findsOneWidget);
      expect(find.text('DATE'), findsOneWidget);
      expect(find.text('START'), findsOneWidget);
      expect(find.text('END'), findsOneWidget);
      expect(find.text('TOTAL HRS'), findsOneWidget);
      expect(find.text('Total · Est. ₱400.00'), findsOneWidget);
      await tester.tap(find.byTooltip('Dismiss message'));
      await tester.pumpAndSettle();

      // Rename batch inline from card action.
      await tester.tap(find.byTooltip('Rename batch'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'December OT');
      await tester.tap(find.text('Save name'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
      expect(find.text('December OT'), findsOneWidget);
      final renamed = (await tester.runAsync(db.readAll))!;
      final batchId = renamed.work.batches.single.id;
      expect(
        RuleCatalog.snapshot(renamed).keys
            .any((k) => k.startsWith('settings.overtimeBatchName:')),
        isFalse,
      );
      expect(renamed.batchName(batchId), 'December OT');
      await tester.tap(find.byTooltip('Dismiss message'));
      await tester.pumpAndSettle();

      // Open batch, mark Received from header status pill, confirm prefilled income, expand receipt.
      await tester.tap(find.text('December OT'));
      await tester.pumpAndSettle();
      expect(find.text('Hours breakdown'), findsOneWidget);
      expect(find.text('Net before rounding'), findsNothing);
      await tester.tap(find.text('Pending').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Received').last);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Overtime compensation'), findsOneWidget);
      expect(find.text('December OT'), findsWidgets);
      expect(
        tester.widget<TextField>(find.byType(TextField).first).controller!.text,
        '400.00',
      );
      await tester.tap(find.text('Add as income').last);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)),
      );
      await tester.pumpAndSettle();
      // Receipt is visible on the card and inside the collapsible Details & receipt dropdown when expanded.
      expect(find.text('Income received · ₱400.00'), findsOneWidget);
      await tester.tap(find.text('Details & receipt'));
      await tester.pumpAndSettle();
      expect(find.text('Income received · ₱400.00'), findsNWidgets(2));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
    },
  );

  testWidgets(
    'Overtime Back preserves Sessions scroll, filter and selection with animations',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final records = [
        for (var i = 1; i <= 20; i++)
          shift('work-$i', 9 * 60, 12 * 60, day: i).copyWith(note: 'Shift $i'),
        shift(
          'study-1',
          14 * 60,
          15 * 60,
          day: 21,
        ).copyWith(kind: 'Study', note: 'Study note'),
      ];
      final data = (await tester.runAsync(() async {
        for (final r in records) {
          await db.into(db.sessions).insert(r);
        }
        await db.saveOvertimeDate(OvertimeDate('2026-12-25'));
        return db.readAll();
      }))!;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [databaseProvider.overrideWithValue(db)],
          child: MaterialApp(
            theme: Design.theme(true),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: false),
              child: child!,
            ),
            home: Scaffold(body: HistoryScreen(data: data)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Apply a Type filter.
      await tester.tap(find.byTooltip('Filters'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Type'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Work').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Show 20 sessions'));
      await tester.pumpAndSettle();
      expect(find.text('20 OF 21 RECORDS'), findsOneWidget);

      // Long-press a row to enter selection mode.
      await tester.longPress(find.text('Shift 20'));
      await tester.pumpAndSettle();
      expect(find.text('1 selected'), findsOneWidget);

      // Scroll down then back up slightly to test non-zero scroll preservation.
      final scrollable = tester.state<ScrollableState>(
        find.byType(Scrollable).first,
      );
      scrollable.position.jumpTo(120);
      await tester.pumpAndSettle();
      final offsetBefore = scrollable.position.pixels;
      expect(offsetBefore, greaterThan(0));

      // Push Overtime from the header (it scrolls with the sliver; jump near top
      // only if needed, keeping a positive offset where the header is visible).
      scrollable.position.jumpTo(12);
      await tester.pumpAndSettle();
      final savedOffset = scrollable.position.pixels;
      expect(savedOffset, greaterThan(0));
      await tester.tap(find.text('Overtime'));
      await tester.pumpAndSettle();
      expect(find.text('No overtime sessions'), findsOneWidget);

      // Also exercise the animated mode toggle inside the sheet.
      await tester.tap(find.text('Add date'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pick any date'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Time range'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cutoff'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('All day'));
      await tester.pumpAndSettle();
      Navigator.of(tester.element(find.text('Add overtime date'))).pop();
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Back to Dates'));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Back to Sessions'));
      await tester.pumpAndSettle();
      expect(find.text('TIME & FOCUS LEDGER'), findsOneWidget);
      expect(find.text('20 OF 21 RECORDS'), findsOneWidget);
      expect(find.text('1 selected'), findsOneWidget);
      final restoredOffset = tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position
          .pixels;
      expect(restoredOffset, closeTo(savedOffset, 1));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
    },
  );

  test('dated windows credit only intersecting work and count outside time as regular', () {
    final record = shift('holiday', 960, 1260, day: 23);
    final overlap = shift('overlap', 1020, 1140, day: 23);
    final ordinary = shift('ordinary', 960, 1020, day: 24);
    final timed = OvertimeDate(record.day, startMinute: 960, endMinute: 1232);
    final ledger = WorkLedger.calculate(
      [record, overlap, ordinary],
      {},
      WorkPolicy(
        breakMinutes: 0,
        standard: 1,
        overtimeDates: {
          record.day: timed,
          '2026-12-25': OvertimeDate('2026-12-25'),
        },
      ),
    );
    expect(ledger.bySession[record.id]!.overtime, 272 * minute);
    expect(ledger.bySession[record.id]!.regular, 28 * minute);
    expect(ledger.bySession[overlap.id]!.overtime, 0);
    expect(ledger.bySession[ordinary.id]!.overtime, hour);
    expect(ledger.byDay['2026-12-25'], isNull);
    final partial = WorkLedger.calculate(
      [overlap],
      {},
      WorkPolicy(breakMinutes: 0, overtimeDates: {record.day: timed}),
    );
    expect(partial.bySession[overlap.id]!.overtime, 2 * hour);
  });

  test('all-day rules apply on their local date and retain break and rounding policy', () {
    final morning = shift('morning', 480, 737, day: 23);
    final overnight = shift('overnight', 23 * 60, 25 * 60, day: 23);
    final ledger = WorkLedger.calculate(
      [morning, overnight],
      {},
      WorkPolicy(
        rounding: 15,
        overtimeDates: {morning.day: OvertimeDate(morning.day)},
      ),
    );
    final holiday = ledger.byDay[morning.day]!;
    expect(holiday.gross, 317 * minute);
    expect(holiday.net, 257 * minute);
    expect(holiday.overtime, 255 * minute);
    expect(holiday.regular, 0);
    expect(ledger.byDay['2026-12-24']!.overtime, 0);
    expect(ledger.byDay['2026-12-24']!.gross, hour);
  });

  test('date changes preserve a batch snapshot and survive backup and policy edits', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final record = shift('holiday', 960, 1260, day: 23);
    final unbatched = shift('unbatched', 960, 1260, day: 24);
    await db.into(db.sessions).insert(record);
    await db.into(db.sessions).insert(unbatched);
    final initial = OvertimeDate(record.day, startMinute: 960, endMinute: 1232);
    final initialUnbatched = OvertimeDate(
      unbatched.day,
      startMinute: 960,
      endMinute: 1232,
    );
    await db.saveOvertimeDate(initial);
    await db.saveOvertimeDate(initialUnbatched);
    await expectLater(db.saveOvertimeDate(initial), throwsStateError);
    await db.saveWorkPolicy(const WorkPolicy(standard: 420));
    final id = await db.createOvertimeBatch({record.id});
    await db.saveOvertimeDate(
      OvertimeDate(record.day, startMinute: 960, endMinute: 1140),
      previousDay: record.day,
    );
    await db.saveOvertimeDate(
      OvertimeDate(unbatched.day, startMinute: 960, endMinute: 1140),
      previousDay: unbatched.day,
    );
    await db.restore(await db.backup());
    final restored = await db.readAll();
    expect(restored.workPolicy.standard, 420);
    expect(restored.workLedger.bySession[record.id]!.overtime, 3 * hour);
    expect(restored.hoursFor(record.id)!.overtime, 3 * hour);
    expect(restored.overtimeForDate(record.day), 3 * hour);
    expect(restored.hoursFor(unbatched.id)!.overtime, 3 * hour);
    expect(restored.overtimeForDate(unbatched.day), 3 * hour);
    expect(restored.batchesById[id], isNotNull);
    expect(RuleCatalog.snapshot(restored)['session.overtime_date_count'], 2);
    expect(RuleCatalog.fieldType('session.overtime_date_count'), 'number');

    // Received requires explicit confirmation and prevents duplicate income.
    final payment = Entry(
      id: 'dated-ot-pay',
      day: record.day,
      kind: 'income',
      amount: 150000,
      currency: 'PHP',
      method: 'Cash',
      category: 'Salary',
      note: 'OT PAY',
    );
    await expectLater(db.recordOvertimeIncome(id, payment), throwsStateError);
    expect(
      await db.setOvertimeBatchStatus(id, OvertimeStatus.received),
      isTrue,
    );
    expect(await db.select(db.entries).get(), isEmpty);
    await db.recordOvertimeIncome(id, payment);
    await expectLater(
      db.recordOvertimeIncome(id, payment.copyWith(id: 'dated-ot-dup')),
      throwsStateError,
    );

    expect(await db.removeOvertimeDate(record.day), isTrue);
    final removed = await db.readAll();
    expect(removed.workPolicy.overtimeDates, hasLength(1));
    expect(removed.hoursFor(record.id)!.overtime, 3 * hour);
    expect(removed.entries.single.occurrence, WorkHoursBook.paymentKey(id));
  });

  test(
    'deducts lunch once, preserves actual time and credits cutoff hours once',
    () {
      final regular = shift('regular', 7 * 60, 16 * 60);
      final late = shift('late', 16 * 60, 18 * 60);
      final ledger = WorkLedger.calculate(
        [regular, late],
        {},
        const WorkPolicy(),
      );
      expect(ledger.bySession['regular']!.gross, 9 * hour);
      expect(ledger.bySession['regular']!.net, 8 * hour);
      expect(ledger.bySession['regular']!.regular, 8 * hour);
      expect(ledger.bySession['late']!.overtime, 2 * hour);
      final group = ledger.combined([regular, late, regular]);
      expect(group.gross, 11 * hour);
      expect(group.credited, 10 * hour);
      expect(group.overtime, 2 * hour);
    },
  );

  test(
    'handles daily overtime, overlaps, signed adjustment and eligibility',
    () {
      final a = shift('a', 5 * 60, 12 * 60);
      final b = shift('b', 11 * 60, 15 * 60);
      final study = shift('study', 17 * 60, 19 * 60).copyWith(kind: 'Study');
      final ledger = WorkLedger.calculate(
        [b, a, study],
        {
          'b': const SessionHour(
            sessionId: 'b',
            breakMinutes: 0,
            adjustmentMinutes: -30,
            status: 'pending',
          ),
        },
        const WorkPolicy(),
      );
      final group = ledger.combined([a, b, study]);
      expect(group.gross, 12 * hour);
      expect(group.net, 10 * hour + 30 * minute);
      expect(ledger.bySession['b']!.overtime, 30 * minute);
      expect(ledger.bySession['study']!.overtime, 0);
    },
  );

  test('splits overnight at local midnight and honors grace, threshold and rounding', () {
    final overnight = shift('night', 23 * 60, 25 * 60 + 12);
    const policy = WorkPolicy(
      breakMinutes: 0,
      grace: 5,
      threshold: 15,
      rounding: 15,
    );
    final ledger = WorkLedger.calculate([overnight], {}, policy);
    expect(ledger.byDay['2026-12-07']!.overtime, hour);
    expect(ledger.byDay['2026-12-08']!.overtime, 0);
    expect(ledger.bySession['night']!.net, 2 * hour + 12 * minute);
    expect(ledger.bySession['night']!.credited, 2 * hour + 15 * minute);
    final short = shift('short', 16 * 60, 16 * 60 + 19, day: 10);
    expect(
      WorkLedger.calculate([short], {}, policy).bySession['short']!.overtime,
      0,
    );
    final invalid = overnight.copyWith(
      id: 'invalid',
      ended: Value(overnight.started),
    );
    expect(WorkLedger.calculate([invalid], {}, policy).bySession, isEmpty);
  });

  test('migrates v3 in place and keeps recorded instants', () async {
    final db = AppDatabase.forTesting(
      NativeDatabase.memory(
        setup: (raw) {
          raw.execute(
            'CREATE TABLE sessions (id TEXT PRIMARY KEY, day TEXT NOT NULL, '
            'kind TEXT NOT NULL, started INTEGER NOT NULL, ended INTEGER, note TEXT NOT NULL)',
          );
          raw.execute(
            "INSERT INTO sessions VALUES ('old', '2026-12-07', 'Work', 1, 10, 'old note')",
          );
          raw.execute('PRAGMA user_version = 3');
        },
      ),
    );
    addTearDown(db.close);
    expect((await db.select(db.sessions).getSingle()).ended, 10);
    expect((await db.readWorkHours()).sessions, isEmpty);
  });

  test(
    'keeps individual status, archives batch policy and records Finance once',
    () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final record = shift('late', 16 * 60, 18 * 60);
      await db.into(db.sessions).insert(record);
      await db.saveSessionHours(record.id, 0, 15, OvertimeStatus.filed);
      final id = await db.createOvertimeBatch({record.id});
      await expectLater(db.createOvertimeBatch({record.id}), throwsStateError);
      await db.pref(
        WorkPolicy.preference,
        const WorkPolicy(cutoff: 1200).encode(),
      );
      final data = await db.readAll();
      expect(data.workLedger.bySession[record.id]!.overtime, 0);
      expect(data.hoursFor(record.id)!.overtime, 2 * hour + 15 * minute);
      expect(data.work.sessions[record.id]!.status, 'filed');
      expect(RuleCatalog.snapshot(data)['session.overtime_batch_count'], 1);
      expect(RuleCatalog.fieldType('session.overtime_seconds'), 'number');
      await db.setOvertimeBatchStatus(id, OvertimeStatus.submitted);
      final entry = Entry(
        id: 'payment',
        day: record.day,
        kind: 'income',
        amount: 120000,
        currency: 'PHP',
        method: 'Cash',
        category: 'Salary',
        note: 'OT PAY',
      );
      await expectLater(db.recordOvertimeIncome(id, entry), throwsStateError);
      await db.setOvertimeBatchStatus(id, OvertimeStatus.received);
      expect(await db.select(db.entries).get(), isEmpty);
      await db.recordOvertimeIncome(id, entry);
      await expectLater(
        db.recordOvertimeIncome(id, entry.copyWith(id: 'duplicate')),
        throwsStateError,
      );
      await db.restore(await db.backup());
      final copy = await db.readAll();
      expect(copy.entries.single.occurrence, WorkHoursBook.paymentKey(id));
      expect(copy.entries.single.amount, 120000);
      expect(copy.work.sessions[record.id]!.batchId, id);
      expect(copy.work.batches.single.paymentRecorded, isTrue);
      await expectLater(
        db.setOvertimeBatchStatus(id, OvertimeStatus.filed),
        throwsStateError,
      );
      await expectLater(
        db.setOvertimeBatchStatus(id, OvertimeStatus.received),
        throwsStateError,
      );
      await db.delete(db.entries).go();
      await expectLater(db.recordOvertimeIncome(id, entry), throwsStateError);
      await db.delete(db.sessions).go();
      expect((await db.readWorkHours()).sessions, isEmpty);
      expect((await db.readWorkHours()).batches.single.id, id);
    },
  );

  test('hourly rate encodes cleanly and rename clears on dissolve', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    const policy = WorkPolicy(hourlyRate: 18550, hourlyRateCurrency: 'PHP');
    expect(policy.estimatedPay(90 * minute), 27825);
    final decoded = WorkPolicy.decode(policy.encode());
    expect(decoded.hourlyRate, 18550);
    expect(decoded.hourlyRateCurrency, 'PHP');
    await db.saveWorkPolicy(policy);
    final s = shift('late', 16 * 60, 18 * 60, day: 12);
    await db.into(db.sessions).insert(s);
    final id = await db.createOvertimeBatch({s.id}, name: 'Week 2 OT');
    await db.restore(await db.backup());
    final restored = await db.readAll();
    expect(restored.workPolicy.hourlyRate, 18550);
    expect(restored.batchName(id), 'Week 2 OT');
    expect(
      RuleCatalog.snapshot(restored)['session.overtime_hourly_rate'],
      185.5,
    );
    await db.renameOvertimeBatch(id, 'Renamed OT');
    expect((await db.readAll()).batchName(id), 'Renamed OT');
    await db.dissolveOvertimeBatch(id);
    expect(
      (await db.readAll()).prefs.containsKey(WorkHoursBook.nameKey(id)),
      isFalse,
    );
  });

  test('WorkPolicy.decode validates hourlyRateCurrency and maxMoneyMinor', () {
    final validJson = const WorkPolicy(
      hourlyRate: maxMoneyMinor,
      hourlyRateCurrency: ' USD ',
    ).encode();
    final decoded = WorkPolicy.decode(validJson);
    expect(decoded.hourlyRate, maxMoneyMinor);
    expect(decoded.hourlyRateCurrency, 'USD');

    final badCurrency = jsonEncode({
      ...jsonDecode(validJson) as Map<String, dynamic>,
      'hourlyRateCurrency': 'XYZ',
    });
    expect(() => WorkPolicy.decode(badCurrency), throwsFormatException);

    final tooLarge = jsonEncode({
      ...jsonDecode(validJson) as Map<String, dynamic>,
      'hourlyRate': maxMoneyMinor + 1,
    });
    expect(() => WorkPolicy.decode(tooLarge), throwsFormatException);
  });

  testWidgets(
    'policy helper uses rateCurrency, clear switches currency in one save, batch card hides zero/overflow est and updates status inline',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final todayStr = dayKey(DateTime.now());
      final otSession = shift('ot-inline', 16 * 60, 18 * 60, day: 20);
      final data = (await tester.runAsync(() async {
        await db.into(db.sessions).insert(otSession);
        await db.pref('currency', 'JPY');
        await db.saveOvertimeDate(OvertimeDate(todayStr));
        await db.saveWorkPolicy(
          const WorkPolicy(
            hourlyRate: maxMoneyMinor,
            hourlyRateCurrency: 'USD',
          ),
        );
        await db.createOvertimeBatch({otSession.id}, name: 'Overflow Batch');
        return db.readAll();
      }))!;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [databaseProvider.overrideWithValue(db)],
          child: MaterialApp(
            theme: Design.theme(true),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: true),
              child: child!,
            ),
            home: Scaffold(body: HistoryScreen(data: data)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Overtime'));
      await tester.pumpAndSettle();

      // #3: Add date skips already-configured today when no unconfigured recorded dates are available.
      await tester.tap(find.text('Add date'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pick any date'));
      await tester.pumpAndSettle();
      expect(
        find.text('This date already has an overtime rule. Open it to edit.'),
        findsNothing,
      );
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Back to Dates'));
      await tester.pumpAndSettle();

      // #2 & #8: Batch card hides overflowed $0.00 estimate and supports inline status switching.
      await tester.tap(find.text('Batches'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Est. \$0.00'), findsNothing);
      await tester.tap(find.text('Pending'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Filed'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
      expect(
        (await tester.runAsync(db.readAll))!.work.batches.single.status,
        OvertimeStatus.filed.name,
      );
      expect(find.text('Filed'), findsOneWidget);
      if (find.byTooltip('Dismiss message').evaluate().isNotEmpty) {
        await tester.tap(find.byTooltip('Dismiss message'));
        await tester.pumpAndSettle();
      }

      // #1 & #7: Policy helper uses rateCurrency (USD, not JPY), and clearing rate switches to JPY in 1 save.
      await tester.tap(find.text('Policy'));
      await tester.pumpAndSettle();
      expect(find.textContaining('1h OT = \$'), findsOneWidget);
      expect(find.textContaining('1h OT = ¥'), findsNothing);
      await tester.tap(find.byTooltip('Clear rate'));
      await tester.pumpAndSettle();
      expect(find.text('Hourly rate · JPY'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '1500');
      await tester.pumpAndSettle();
      expect(find.textContaining('1h OT = ¥1,500'), findsOneWidget);
      await tester.tap(find.text('Save policy'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
      final savedPolicy = (await tester.runAsync(db.readAll))!.workPolicy;
      expect(savedPolicy.hourlyRate, 1500);
      expect(savedPolicy.hourlyRateCurrency, 'JPY');
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
    },
  );

  testWidgets(
    'setAllDayOvertimeDates upgrades timed windows, preserves batches, and toggles live in Session hours',
    (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final timed = shift('timed-s', 9 * 60, 11 * 60, day: 14);
      final batched = shift('batch-s', 16 * 60, 18 * 60, day: 15);
      await tester.runAsync(() async {
        await db.into(db.sessions).insert(timed);
        await db.into(db.sessions).insert(batched);
        await db.saveOvertimeDate(
          OvertimeDate(timed.day, startMinute: 10 * 60, endMinute: 12 * 60),
        );
        await db.createOvertimeBatch({batched.id}, name: 'Frozen');
      });

      // Upgrading a timed window to all-day changes unbatched OT without touching frozen batch policy.
      final upgraded = await tester.runAsync(
        () => db.setAllDayOvertimeDates({timed.day}, enabled: true),
      );
      expect(upgraded, 1);
      final afterUpgrade = (await tester.runAsync(db.readAll))!;
      expect(afterUpgrade.workPolicy.overtimeDates[timed.day]?.allDay, isTrue);
      expect(afterUpgrade.hoursFor(timed.id)?.overtime, 1 * hour);
      final batchBefore = afterUpgrade.work.batches.single;
      final batchTotalBefore = afterUpgrade.batchLedger(batchBefore).combined([
        batched,
      ]).overtime;

      // Clearing multiple dates atomically removes rules while keeping frozen batch totals intact.
      final cleared = await tester.runAsync(
        () =>
            db.setAllDayOvertimeDates({timed.day, batched.day}, enabled: false),
      );
      expect(cleared, 1);
      final afterClear = (await tester.runAsync(db.readAll))!;
      expect(afterClear.workPolicy.overtimeDates, isEmpty);
      expect(
        afterClear.batchLedger(afterClear.work.batches.single).combined([
          batched,
        ]).overtime,
        batchTotalBefore,
      );

      // Live toggle inside Session hours updates overtime immediately.
      await tester.pumpWidget(
        ProviderScope(
          overrides: [databaseProvider.overrideWithValue(db)],
          child: MaterialApp(
            theme: Design.theme(false),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: true),
              child: child!,
            ),
            home: Consumer(
              builder: (context, ref, _) => Scaffold(
                body: ref
                    .watch(dataProvider)
                    .when(
                      data: (data) => HistoryScreen(data: data),
                      loading: () => const SizedBox(),
                      error: (e, _) => Text('$e'),
                    ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Work').first);
      await tester.pumpAndSettle();
      // Open the unbatched timed session via SessionForm -> Work hours.
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('09:00'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Work hours'));
      await tester.pumpAndSettle();
      expect(find.text('All-day OT date'), findsOneWidget);
      final sw = find.byType(Switch);
      expect(tester.widget<Switch>(sw).value, isFalse);
      await tester.tap(sw);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
      expect(tester.widget<Switch>(sw).value, isTrue);
      expect(find.text('1h'), findsAtLeastNWidgets(2));
      expect(
        (await tester.runAsync(db.readAll))!
            .workPolicy
            .overtimeDates[timed.day]
            ?.allDay,
        isTrue,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
    },
  );

  testWidgets(
    'Create a Batch picker shows notes, filters by note/notes flag, and converts 0m OT inline',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final otWithNote = shift(
        'ot-note',
        16 * 60,
        18 * 60,
        day: 22,
      ).copyWith(note: 'Deploy release');
      final otNoNote = shift('ot-blank', 16 * 60, 17 * 60, day: 21);
      final regularZeroOt = shift(
        'reg-0',
        9 * 60,
        11 * 60,
        day: 20,
      ).copyWith(note: 'Regular sprint work');
      final data = (await tester.runAsync(() async {
        await db.into(db.sessions).insert(otWithNote);
        await db.into(db.sessions).insert(otNoNote);
        await db.into(db.sessions).insert(regularZeroOt);
        return db.readAll();
      }))!;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [databaseProvider.overrideWithValue(db)],
          child: MaterialApp(
            theme: Design.theme(true),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: true),
              child: child!,
            ),
            home: Scaffold(body: HistoryScreen(data: data)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Overtime'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Batches'));
      await tester.pumpAndSettle();

      // Header pill highlights undated policy OT properly with accurate semantics.
      final semantics = tester.ensureSemantics();
      try {
        expect(find.text('3h ready'), findsOneWidget);
        expect(
          find.semantics.byLabel('3h overtime ready to batch'),
          findsOneWidget,
        );
      } finally {
        semantics.dispose();
      }

      await tester.tap(find.text('Create a Batch'));
      await tester.pumpAndSettle();
      expect(find.text('Deploy release'), findsOneWidget);
      expect(find.text('Regular sprint work'), findsNothing);
      expect(find.text('Showing 2 of 2'), findsOneWidget);

      // With notes filter hides unnoted OT row.
      await tester.tap(find.text('With notes'));
      await tester.pumpAndSettle();
      expect(find.text('Showing 1 of 2'), findsOneWidget);
      expect(find.text('Deploy release'), findsOneWidget);

      // Search narrows by note text.
      await tester.enterText(find.byType(TextField).at(1), 'sprint');
      await tester.pumpAndSettle();
      expect(find.text('No sessions match your filters.'), findsOneWidget);
      await tester.tap(find.text('Reset filters'));
      await tester.pumpAndSettle();

      // Include 0m OT reveals regular session with inline Mark all-day OT.
      await tester.ensureVisible(find.text('Include 0m OT'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Include 0m OT'));
      await tester.pumpAndSettle();
      expect(find.text('Regular sprint work'), findsOneWidget);
      expect(find.text('Mark all-day OT'), findsOneWidget);
      await tester.tap(find.text('Mark all-day OT'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Create batch (1) · 1h OT'), findsOneWidget);
      await tester.tap(find.byTooltip('Dismiss message'));
      await tester.pumpAndSettle();

      // Select Deploy release too, name the batch, and create it.
      await tester.tap(find.text('Deploy release'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Sprint OT');
      await tester.tap(find.text('Create batch (2) · 3h OT'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Sprint OT'), findsOneWidget);
      // Session notes are visible inside the Saved Batches table too.
      expect(find.text('Deploy release'), findsOneWidget);
      expect(find.text('Regular sprint work'), findsOneWidget);
      await tester.tap(find.byTooltip('Dismiss message'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
    },
  );

  testWidgets(
    'Policy dirty-state gates Save, shows unsaved pill, validates rate, guards Back, and Saved Batches filter by status',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final s1 = shift(
        'b-s1',
        16 * 60,
        18 * 60,
        day: 10,
      ).copyWith(note: 'Batched note');
      final s2 = shift('b-s2', 16 * 60, 18 * 60, day: 11);
      final data = (await tester.runAsync(() async {
        await db.into(db.sessions).insert(s1);
        await db.into(db.sessions).insert(s2);
        final id1 = await db.createOvertimeBatch({s1.id}, name: 'Pending One');
        final id2 = await db.createOvertimeBatch({s2.id}, name: 'Filed One');
        await db.setOvertimeBatchStatus(id2, OvertimeStatus.filed);
        expect(id1, isNotEmpty);
        return db.readAll();
      }))!;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [databaseProvider.overrideWithValue(db)],
          child: MaterialApp(
            theme: Design.theme(true),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: true),
              child: child!,
            ),
            home: Scaffold(body: HistoryScreen(data: data)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Overtime'));
      await tester.pumpAndSettle();

      // Saved Batches status filter strip (ElasticMeasuredTabs) appears with 2+ batches.
      await tester.tap(find.text('Batches'));
      await tester.pumpAndSettle();
      expect(find.text('Pending One'), findsOneWidget);
      expect(find.text('Filed One'), findsOneWidget);
      expect(find.text('Batched note'), findsOneWidget);
      await tester.ensureVisible(find.text('Filed').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Filed').first);
      await tester.pumpAndSettle();
      expect(find.text('Filed One'), findsOneWidget);
      expect(find.text('Pending One'), findsNothing);
      await tester.ensureVisible(find.text('Received').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Received').first);
      await tester.pumpAndSettle();
      expect(find.text('No received batches'), findsOneWidget);
      await tester.tap(find.text('Show all'));
      await tester.pumpAndSettle();
      expect(find.text('Pending One'), findsOneWidget);

      // Policy starts clean with Save disabled and no unsaved pill.
      await tester.tap(find.text('Policy'));
      await tester.pumpAndSettle();
      expect(find.text('Changes not saved'), findsNothing);
      final saveFinder = find.widgetWithText(FilledButton, 'Save policy');
      if (saveFinder.evaluate().isNotEmpty) {
        expect(tester.widget<FilledButton>(saveFinder).onPressed, isNull);
      }

      // Invalid rate shows inline error and top unsaved pill.
      await tester.enterText(find.byType(TextField), 'abc');
      await tester.pumpAndSettle();
      expect(find.text('Changes not saved'), findsOneWidget);
      expect(find.textContaining('Enter a valid amount for'), findsOneWidget);

      // Reverting rate clears dirty state & unsaved pill.
      await tester.enterText(find.byType(TextField), '');
      await tester.pumpAndSettle();
      expect(find.text('Changes not saved'), findsNothing);

      // Changing a chip enables dirty pill and guards Back navigation.
      await tester.tap(find.text('7h'));
      await tester.pumpAndSettle();
      expect(find.text('Changes not saved'), findsOneWidget);
      await tester.tap(find.byTooltip('Back to Sessions'));
      await tester.pumpAndSettle();
      expect(find.text('Discard changes?'), findsOneWidget);
      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();
      expect(find.text('TIME & FOCUS LEDGER'), findsOneWidget);

      // Session hours for a batched session hides standalone editable Overtime status.
      await tester.tap(find.text('Batched note'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Work hours'));
      await tester.pumpAndSettle();
      expect(find.text('Overtime status'), findsNothing);
      expect(find.text('Pending One · Pending'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
    },
  );

  test('custom day cutoff overrides policy cutoff without deducting break from post-cutoff OT', () {
    // Shift 08:00-18:00 with policy cutoff 16:20 and 60m default break.
    final s = shift('early-off', 8 * 60, 18 * 60, day: 18);
    final policy = WorkPolicy(
      cutoff: 16 * 60 + 20,
      breakMinutes: 60,
      overtimeDates: {
        s.day: OvertimeDate(s.day, startMinute: 14 * 60, endMinute: 1440),
      },
    );
    final ledger = WorkLedger.calculate([s], {}, policy);
    final totals = ledger.bySession[s.id]!;
    expect(totals.overtime, 4 * hour);
    expect(totals.regular, 5 * hour);
    final expectedStart = DateTime(2026, 12, 18, 14, 0).millisecondsSinceEpoch;
    final expectedEnd = DateTime(2026, 12, 18, 18, 0).millisecondsSinceEpoch;
    expect(totals.overtimeStart, expectedStart);
    expect(totals.overtimeEnd, expectedEnd);
  });

  testWidgets(
    'Dates tab edits cutoff, Add date ghosts OT rows, batch sheet edits/deletes/adds rows, and animated tab switches do not overlap',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final s1 = shift(
        'd-ot',
        8 * 60,
        18 * 60,
        day: 10,
      ).copyWith(note: 'Day 10 shift');
      final s2 = shift(
        'd-reg',
        9 * 60,
        12 * 60,
        day: 11,
      ).copyWith(note: 'Day 11 regular');
      final s3 = shift(
        'd-extra',
        14 * 60,
        18 * 60,
        day: 12,
      ).copyWith(note: 'Day 12 extra OT');
      final data = (await tester.runAsync(() async {
        await db.pref('clockFormat', '24');
        await db.saveWorkPolicy(
          const WorkPolicy(cutoff: 16 * 60 + 20, breakMinutes: 60),
        );
        await db.into(db.sessions).insert(s1);
        await db.into(db.sessions).insert(s2);
        await db.into(db.sessions).insert(s3);
        await db.createOvertimeBatch({s1.id}, name: 'Edit Batch');
        return db.readAll();
      }))!;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [databaseProvider.overrideWithValue(db)],
          child: MaterialApp(
            theme: Design.theme(true),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: false),
              child: child!,
            ),
            home: Scaffold(body: HistoryScreen(data: data)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Overtime'));
      await tester.pumpAndSettle();

      // Dates tab shows only OT sessions (s1 and s3), hiding 0m OT s2.
      expect(find.text('Day 10 shift'), findsOneWidget);
      expect(find.text('Day 12 extra OT'), findsOneWidget);
      expect(find.text('Day 11 regular'), findsNothing);

      // Animated tab switching must never stack outgoing and incoming tabs simultaneously.
      await tester.tap(find.text('Batches'));
      await tester.pump(const Duration(milliseconds: 60));
      expect(find.text('SAVED BATCHES'), findsOneWidget);
      expect(find.text('Day 12 extra OT'), findsNothing);
      expect(find.text('OVERTIME SESSIONS'), findsNothing);
      await tester.pumpAndSettle();

      // Back to Dates and tap Day 10 shift to customize its cutoff from 16:20 -> 14:00.
      await tester.tap(find.text('Dates'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Day 10 shift'));
      await tester.pumpAndSettle();
      expect(find.text('Cutoff time'), findsOneWidget);
      await tester.tap(find.text('14:00'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save date'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
      final afterCutoff = (await tester.runAsync(db.readAll))!;
      expect(
        afterCutoff.workPolicy.overtimeDates[s1.day]?.startMinute,
        14 * 60,
      );
      expect(afterCutoff.workPolicy.overtimeDates[s1.day]?.endMinute, 1440);
      if (find.byTooltip('Dismiss message').evaluate().isNotEmpty) {
        await tester.tap(find.byTooltip('Dismiss message'));
        await tester.pumpAndSettle();
      }

      // Open Add date screen: all 3 sessions appear; tapping OT session toasts; tapping 0m OT opens sheet.
      await tester.tap(find.text('Add date'));
      await tester.pumpAndSettle();
      expect(find.text('Day 10 shift'), findsOneWidget);
      expect(find.text('Day 11 regular'), findsOneWidget);
      expect(find.text('Day 12 extra OT'), findsOneWidget);
      await tester.tap(find.text('Day 10 shift'));
      await tester.pumpAndSettle();
      expect(find.text('Already shown in Overtime dates.'), findsOneWidget);
      await tester.tap(find.byTooltip('Dismiss message'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Day 11 regular'));
      await tester.pumpAndSettle();
      expect(find.text('Add overtime date'), findsOneWidget);
      Navigator.of(tester.element(find.text('Add overtime date'))).pop();
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Back to Dates'));
      await tester.pumpAndSettle();

      // Open Edit Batch: table at top with EEE, d MMM date format, status pill in header, Hours breakdown collapsed.
      await tester.tap(find.text('Batches'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit Batch'));
      await tester.pumpAndSettle();
      expect(find.text('DATE'), findsWidgets);
      expect(
        find.text(DateFormat('EEE, d MMM').format(calendarDate(s1.day))),
        findsWidgets,
      );
      expect(find.text('Hours breakdown'), findsOneWidget);
      expect(find.text('Net before rounding'), findsNothing);
      final tableDy = tester.getTopLeft(find.text('START').last).dy;
      final breakdownDy = tester.getTopLeft(find.text('Hours breakdown')).dy;
      expect(tableDy, lessThan(breakdownDy));

      // Add Day 12 extra OT to existing batch via (+) button.
      await tester.tap(find.byTooltip('Add overtime sessions'));
      await tester.pumpAndSettle();
      expect(find.text('Add to Edit Batch'), findsOneWidget);
      await tester.tap(find.text('Day 12 extra OT'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add to batch (1) · 1h 40m OT'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await tester.pumpAndSettle();
      final afterAdd = (await tester.runAsync(db.readAll))!;
      expect(
        afterAdd.work.members(
          afterAdd.work.batches.single.id,
          afterAdd.sessions,
        ),
        hasLength(2),
      );
      if (find.byTooltip('Dismiss message').evaluate().isNotEmpty) {
        await tester.tap(find.byTooltip('Dismiss message'));
        await tester.pumpAndSettle();
      }

      // Long-press a row -> Edit opens _EditBatchSessionSheet -> save new Start (16:20 -> 15:20).
      await tester.longPress(find.text('Day 12 extra OT').last);
      await tester.pumpAndSettle();
      expect(find.text('1 selected'), findsOneWidget);
      expect(find.text('Edit'), findsOneWidget);
      expect(find.text('Delete'), findsOneWidget);
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      expect(find.text('Edit overtime'), findsOneWidget);
      await tester.tap(find.text('Start').last);
      await tester.pumpAndSettle();
      final semantics = tester.ensureSemantics();
      try {
        tester.semantics.performAction(
          find.semantics.byLabel('Hour'),
          SemanticsAction.decrease,
        );
        await tester.pumpAndSettle();
      } finally {
        semantics.dispose();
      }
      await tester.tap(find.byKey(const ValueKey('radial-picker-save')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await tester.pumpAndSettle();
      final afterEditBatch = (await tester.runAsync(db.readAll))!;
      final updatedBatch = afterEditBatch.work.batches.single;
      final editedPolicy = WorkPolicy.decode(updatedBatch.policy);
      expect(editedPolicy.overtimeDates[s3.day]?.startMinute, 15 * 60 + 20);
      expect(editedPolicy.overtimeDates[s3.day]?.endMinute, 1440);
      expect(
        afterEditBatch.workPolicy.overtimeDates[s3.day]?.startMinute,
        15 * 60 + 20,
      );
      expect(afterEditBatch.workPolicy.overtimeDates[s3.day]?.endMinute, 1440);
      expect(
        afterEditBatch.sessions.firstWhere((s) => s.id == s3.id).started,
        s3.started,
      );
      if (find.byTooltip('Dismiss message').evaluate().isNotEmpty) {
        await tester.tap(find.byTooltip('Dismiss message'));
        await tester.pumpAndSettle();
      }

      // Long-press row -> Delete removes it from the batch while preserving session record.
      await tester.longPress(find.text('Day 12 extra OT').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(find.text('Remove from batch?'), findsOneWidget);
      await tester.tap(find.text('Remove'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await tester.pumpAndSettle();
      final afterDelete = (await tester.runAsync(db.readAll))!;
      expect(
        afterDelete.work.members(updatedBatch.id, afterDelete.sessions),
        hasLength(1),
      );
      expect(afterDelete.sessions.any((s) => s.id == s3.id), isTrue);

      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
    },
  );

  test('updateBatchSessionOvertime syncs End to session.ended, Start to cutoff, rejects Start < clock-in, and keeps All-day rules on End-only edit', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final s = shift('edit-sync', 9 * 60, 18 * 60, day: 15);
    final allDay = shift('all-day-edit', 10 * 60, 14 * 60, day: 16);
    await db.into(db.sessions).insert(s);
    await db.into(db.sessions).insert(allDay);
    await db.saveOvertimeDate(OvertimeDate(allDay.day));
    final batchId = await db.createOvertimeBatch({s.id, allDay.id});

    // Moving End earlier updates session.ended directly.
    await db.updateBatchSessionOvertime(
      batchId,
      s.id,
      startMinute: 16 * 60,
      endMinute: 17 * 60,
      startChanged: false,
    );
    var after = await db.readAll();
    final updatedEndEarlier = after.sessions.firstWhere((r) => r.id == s.id);
    expect(
      updatedEndEarlier.ended,
      DateTime(2026, 12, 15, 17, 0).millisecondsSinceEpoch,
    );
    expect(updatedEndEarlier.started, s.started);

    // Moving End later updates session.ended and moving Start updates both batch and global cutoffs.
    await db.updateBatchSessionOvertime(
      batchId,
      s.id,
      startMinute: 14 * 60,
      endMinute: 19 * 60,
      startChanged: true,
    );
    after = await db.readAll();
    final updatedBoth = after.sessions.firstWhere((r) => r.id == s.id);
    expect(
      updatedBoth.ended,
      DateTime(2026, 12, 15, 19, 0).millisecondsSinceEpoch,
    );
    expect(updatedBoth.started, s.started);
    expect(after.workPolicy.overtimeDates[s.day]?.startMinute, 14 * 60);
    expect(after.workPolicy.overtimeDates[s.day]?.endMinute, 1440);
    final batchPolicy = WorkPolicy.decode(after.batchesById[batchId]!.policy);
    expect(batchPolicy.overtimeDates[s.day]?.startMinute, 14 * 60);
    expect(batchPolicy.overtimeDates[s.day]?.endMinute, 1440);

    // Reject Start earlier than clock-in (09:00).
    await expectLater(
      db.updateBatchSessionOvertime(
        batchId,
        s.id,
        startMinute: 8 * 60,
        endMinute: 19 * 60,
        startChanged: true,
      ),
      throwsFormatException,
    );

    // Editing only End on an All-day OT date preserves the All-day rule.
    await db.updateBatchSessionOvertime(
      batchId,
      allDay.id,
      startMinute: 10 * 60,
      endMinute: 15 * 60,
      startChanged: false,
    );
    after = await db.readAll();
    expect(after.workPolicy.overtimeDates[allDay.day]?.allDay, isTrue);
    expect(
      WorkPolicy.decode(after.batchesById[batchId]!.policy)
          .overtimeDates[allDay.day]
          ?.allDay,
      isTrue,
    );
    expect(
      after.sessions.firstWhere((r) => r.id == allDay.id).ended,
      DateTime(2026, 12, 16, 15, 0).millisecondsSinceEpoch,
    );
  });

  test('saveOvertimeDate and removeOvertimeDate auto-remove 0m-OT members and dissolve empty unpaid batches', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final s = shift('auto-drop', 10 * 60, 14 * 60, day: 17);
    await db.into(db.sessions).insert(s);
    await db.saveOvertimeDate(OvertimeDate(s.day));
    final batchId = await db.createOvertimeBatch({s.id}, name: 'Temp Batch');

    // Raising cutoff past session end drops OT to 0m, removing member and dissolving empty batch.
    await db.saveOvertimeDate(
      OvertimeDate(s.day, startMinute: 15 * 60, endMinute: 1440),
      previousDay: s.day,
    );
    var after = await db.readAll();
    expect(after.batchesById[batchId], isNull);
    expect(after.prefs.containsKey(WorkHoursBook.nameKey(batchId)), isFalse);
    expect(after.sessions.any((r) => r.id == s.id), isTrue);

    // Same dissolve behavior when removing the date rule that made the session eligible.
    await db.saveOvertimeDate(OvertimeDate(s.day), previousDay: s.day);
    final batchId2 = await db.createOvertimeBatch({s.id});
    expect(await db.removeOvertimeDate(s.day), isTrue);
    after = await db.readAll();
    expect(after.batchesById[batchId2], isNull);
    expect(after.sessions.any((r) => r.id == s.id), isTrue);
  });

  testWidgets(
    'Paid dates row shows locked toast and paid batch status pill is read-only',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final s = shift(
        'paid-lock',
        8 * 60,
        18 * 60,
        day: 19,
      ).copyWith(note: 'Paid Sunday shift');
      final data = (await tester.runAsync(() async {
        await db.into(db.sessions).insert(s);
        final id = await db.createOvertimeBatch({s.id}, name: 'Locked Batch');
        await db.setOvertimeBatchStatus(id, OvertimeStatus.received);
        await db.recordOvertimeIncome(
          id,
          Entry(
            id: 'paid-lock-entry',
            day: s.day,
            kind: 'income',
            amount: 50000,
            currency: 'PHP',
            method: 'Cash',
            category: 'Salary',
            note: 'OT PAY',
          ),
        );
        return db.readAll();
      }))!;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [databaseProvider.overrideWithValue(db)],
          child: MaterialApp(
            theme: Design.theme(true),
            home: Scaffold(body: HistoryScreen(data: data)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Overtime'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Paid Sunday shift'));
      await tester.pumpAndSettle();
      expect(find.text('Paid overtime batches are locked.'), findsOneWidget);
      expect(find.text('Cutoff time'), findsNothing);
      await tester.tap(find.byTooltip('Dismiss message'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Batches'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Locked Batch'));
      await tester.pumpAndSettle();
      expect(find.text('Details & receipt'), findsOneWidget);
      expect(find.text('Net before rounding'), findsNothing);
      expect(
        find.bySemanticsLabel(
          RegExp('Status: Income received, locked after payment'),
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Income received').last);
      await tester.pumpAndSettle();
      expect(find.text('Pending'), findsNothing);

      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    },
  );

  test('WorkPolicy.overtimeWeekdays counts Sunday as whole-day OT with break, allows per-date override, and round-trips backups', () async {
    // 2026-12-20 is Sunday; 2026-12-21 is Monday.
    final sunday = shift('sun', 9 * 60, 15 * 60, day: 20);
    final monday = shift('mon', 9 * 60, 15 * 60, day: 21);
    final policy = WorkPolicy(
      cutoff: 16 * 60,
      breakMinutes: 60,
      overtimeWeekdays: const {DateTime.sunday},
    );
    expect(calendarDate(sunday.day).weekday, DateTime.sunday);
    final ledger = WorkLedger.calculate([sunday, monday], {}, policy);
    expect(ledger.bySession[sunday.id]!.overtime, 5 * hour);
    expect(ledger.bySession[sunday.id]!.regular, 0);
    expect(ledger.bySession[monday.id]!.overtime, 0);

    // Per-date rule overrides the recurring weekday rule for that specific Sunday.
    final overridden = WorkPolicy(
      cutoff: 16 * 60,
      breakMinutes: 60,
      overtimeWeekdays: const {DateTime.sunday},
      overtimeDates: {
        sunday.day: OvertimeDate(
          sunday.day,
          startMinute: 12 * 60,
          endMinute: 1440,
        ),
      },
    );
    final overrideLedger = WorkLedger.calculate([sunday], {}, overridden);
    expect(overrideLedger.bySession[sunday.id]!.overtime, 3 * hour);
    expect(overrideLedger.bySession[sunday.id]!.regular, 2 * hour);

    // Encode/decode validation, backup/restore, and RuleCatalog snapshot.
    expect(
      () => WorkPolicy.decode(
        jsonEncode({
          'standard': 480,
          'cutoff': 960,
          'break': 60,
          'grace': 0,
          'threshold': 0,
          'rounding': 1,
          'eligibility': 'workAndOjt',
          'basis': 'both',
          'overtimeWeekdays': [0],
        }),
      ),
      throwsFormatException,
    );
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    await db.into(db.sessions).insert(sunday);
    await db.saveWorkPolicy(policy);
    await db.restore(await db.backup());
    final restored = await db.readAll();
    expect(restored.workPolicy.overtimeWeekdays, {DateTime.sunday});
    expect(RuleCatalog.snapshot(restored)['session.overtime_weekday_count'], 1);
    expect(RuleCatalog.fieldType('session.overtime_weekday_count'), 'number');
  });

  testWidgets(
    'Policy More rules toggles whole-day overtime weekdays and saves with policy',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final sunday = shift(
        'sun-ui',
        9 * 60,
        15 * 60,
        day: 20,
      ).copyWith(note: 'Sunday shift');
      final data = (await tester.runAsync(() async {
        await db.into(db.sessions).insert(sunday);
        return db.readAll();
      }))!;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [databaseProvider.overrideWithValue(db)],
          child: MaterialApp(
            theme: Design.theme(true),
            home: Scaffold(body: HistoryScreen(data: data)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Overtime'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Policy'));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('More rules'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.text('More rules'));
      await tester.pumpAndSettle();
      expect(find.text('ALL-DAY OVERTIME DAYS'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Sun'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.text('Sun'));
      await tester.pumpAndSettle();
      expect(find.text('Changes not saved'), findsOneWidget);
      await tester.tap(find.text('Save policy'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await tester.pumpAndSettle();

      final saved = (await tester.runAsync(db.readAll))!;
      expect(saved.workPolicy.overtimeWeekdays, {DateTime.sunday});
      await tester.tap(find.text('Dates'));
      await tester.pumpAndSettle();
      expect(find.text('Sunday shift'), findsOneWidget);
      expect(find.text('All-day (Sun)'), findsOneWidget);

      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    },
  );
}
