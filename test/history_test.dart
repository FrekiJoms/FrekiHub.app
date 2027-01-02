import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freki_hub/data.dart';
import 'package:freki_hub/design.dart';
import 'package:freki_hub/screens.dart';

void main() {
  testWidgets(
    'Sessions compact layout shows inline summary, flat rows, filter sheet, sort, table toggle and contextual selection on narrow screen',
    (tester) async {
      tester.view.physicalSize = const Size(320, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final day1 = DateTime(2026, 10, 5, 9, 0); // Monday
      final day2 = DateTime(2026, 11, 6, 14, 0); // Friday
      final sessions = [
        Session(
          id: 's1',
          day: dayKey(day1),
          kind: 'OJT',
          started: day1.millisecondsSinceEpoch,
          ended: day1.add(const Duration(hours: 2)).millisecondsSinceEpoch,
          note: 'Automatic · Office',
        ),
        Session(
          id: 's2',
          day: dayKey(day2),
          kind: 'Study',
          started: day2.millisecondsSinceEpoch,
          ended: day2.add(const Duration(minutes: 45)).millisecondsSinceEpoch,
          note: 'Algorithms review',
        ),
      ];
      final data = AppData(sessions, [], [], {});

      await tester.pumpWidget(
        ProviderScope(
          overrides: [databaseProvider.overrideWithValue(db)],
          child: MaterialApp(
            theme: Design.theme(true),
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(320, 720),
                padding: EdgeInsets.only(bottom: 24),
                viewPadding: EdgeInsets.only(bottom: 24),
                textScaler: TextScaler.linear(1.3),
                disableAnimations: true,
              ),
              child: Scaffold(body: HistoryScreen(data: data)),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('TIME & FOCUS LEDGER'), findsOneWidget);
      expect(find.text('SESSIONS'), findsOneWidget);
      expect(find.text('2h 45m'), findsOneWidget);
      expect(find.text('2 RECORDS'), findsOneWidget);
      expect(find.text('Condition set'), findsOneWidget);
      // Summary and flat list do not wrap records in Surface cards.
      expect(find.byType(Surface), findsNothing);
      // Single continuous scroll view without nested vertical ListView in list mode.
      expect(find.byType(CustomScrollView), findsOneWidget);
      expect(find.byType(ListView), findsNothing);
      // Both records are visible immediately without scrolling.
      expect(find.text('Algorithms review'), findsOneWidget);
      expect(find.text('Automatic · Office'), findsOneWidget);

      // Search filters rows and updates inline summary and record count.
      await tester.enterText(find.byType(TextField), 'Algorithms');
      await tester.pumpAndSettle();
      expect(find.text('1 OF 2 RECORDS'), findsOneWidget);
      expect(find.text('45m'), findsOneWidget);
      await tester.tap(find.byTooltip('Clear search'));
      await tester.pumpAndSettle();
      expect(find.text('2 RECORDS'), findsOneWidget);

      // Open Filters sheet from search bar and filter by Type.
      await tester.tap(find.byTooltip('Filters'));
      await tester.pumpAndSettle();
      expect(find.text('Filters'), findsOneWidget);
      expect(find.text('Date & time format'), findsOneWidget);
      await tester.tap(find.text('Type'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OJT').last);
      await tester.pumpAndSettle();
      expect(find.text('Show 1 session'), findsOneWidget);
      await tester.tap(find.text('Show 1 session'));
      await tester.pumpAndSettle();
      expect(find.text('1 OF 2 RECORDS'), findsOneWidget);

      // Reset inline from toolbar.
      await tester.tap(find.text('Reset'));
      await tester.pumpAndSettle();
      expect(find.text('2 RECORDS'), findsOneWidget);

      // Sort menu and direction toggle.
      await tester.tap(find.text('Date'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Duration').last);
      await tester.pumpAndSettle();
      expect(find.text('Duration'), findsOneWidget);
      await tester.tap(find.byTooltip('Descending; switch to ascending'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Ascending; switch to descending'), findsOneWidget);

      // Switch to Table view and back to List view via compact options menu.
      await tester.tap(find.byTooltip('View and selection options'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Table view'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Scroll sideways for more columns'),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip('View and selection options'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('List view'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Scroll sideways for more columns'),
        findsNothing,
      );

      // Contextual selection via long press on a flat row.
      await tester.longPress(find.text('Algorithms review'));
      await tester.pumpAndSettle();
      expect(find.text('1 selected'), findsOneWidget);
      expect(find.text('Delete 1'), findsOneWidget);
      await tester.tap(find.text('Select visible'));
      await tester.pumpAndSettle();
      expect(find.text('2 selected'), findsOneWidget);
      expect(find.text('Delete 2'), findsOneWidget);
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(find.text('Delete 2'), findsNothing);

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Sessions bulk delete and Date & time format sheet (via Filters) persist changes',
    (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final now = DateTime(2026, 10, 5, 15, 10);
      await tester.runAsync(() async {
        await db
            .into(db.sessions)
            .insert(
              Session(
                id: 'del-1',
                day: dayKey(now),
                kind: 'Work',
                started: now.millisecondsSinceEpoch,
                ended: now.add(const Duration(hours: 1)).millisecondsSinceEpoch,
                note: 'To remove',
              ),
            );
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [databaseProvider.overrideWithValue(db)],
          child: MaterialApp(
            theme: Design.theme(false),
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

      // Verify compact section proportions on large mobile screen.
      final headerTop = tester.getTopLeft(find.text('TIME & FOCUS LEDGER')).dy;
      final summaryTop = tester.getTopLeft(find.text('1h 00m')).dy;
      final searchTop = tester.getTopLeft(find.byType(TextField)).dy;
      final toolbarTop = tester.getTopLeft(find.text('1 RECORD')).dy;
      final firstRowTop = tester.getTopLeft(find.text('To remove')).dy;
      expect(summaryTop - headerTop, lessThanOrEqualTo(125));
      expect(searchTop - summaryTop, lessThanOrEqualTo(140));
      expect(toolbarTop - searchTop, lessThanOrEqualTo(72));
      expect(firstRowTop, lessThan(460));

      // Change clock format via Date & time option inside Filters sheet.
      await tester.tap(find.byTooltip('Filters'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Date & time format'));
      await tester.pumpAndSettle();
      expect(find.text('CLOCK FORMAT'), findsOneWidget);
      await tester.tap(find.textContaining('12-hour ·'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Clock format updated'), findsOneWidget);
      expect(
        (await tester.runAsync(() => db.readPreferences()))!['clockFormat'],
        '12',
      );
      await tester.tap(find.byTooltip('Dismiss message'));
      await tester.pumpAndSettle();

      // Contextual bulk delete via options menu in List view.
      await tester.tap(find.byTooltip('View and selection options'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Select sessions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('To remove'));
      await tester.pumpAndSettle();
      expect(find.text('1 selected'), findsOneWidget);
      await tester.tap(find.text('Delete 1'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete').last);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
      expect((await tester.runAsync(() => db.readAll()))!.sessions, isEmpty);
      expect(find.text('Selected sessions deleted'), findsOneWidget);
      expect(find.byIcon(DataAction.deleted.icon), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'Long-pressing a session lets you mark and clear all-day OT across single or multiple dates',
    (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final day1 = DateTime(2026, 10, 5, 9, 0);
      final day2 = DateTime(2026, 10, 6, 9, 0);
      await tester.runAsync(() async {
        await db
            .into(db.sessions)
            .insert(
              Session(
                id: 'ot-1',
                day: dayKey(day1),
                kind: 'Work',
                started: day1.millisecondsSinceEpoch,
                ended: day1
                    .add(const Duration(hours: 2))
                    .millisecondsSinceEpoch,
                note: 'Morning shift',
              ),
            );
        await db
            .into(db.sessions)
            .insert(
              Session(
                id: 'ot-2',
                day: dayKey(day2),
                kind: 'Work',
                started: day2.millisecondsSinceEpoch,
                ended: day2
                    .add(const Duration(hours: 3))
                    .millisecondsSinceEpoch,
                note: 'Second shift',
              ),
            );
      });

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

      // Long-press first session and mark its date as all-day OT.
      await tester.longPress(find.text('Morning shift'));
      await tester.pumpAndSettle();
      expect(find.text('Mark all-day OT'), findsOneWidget);
      await tester.tap(find.text('Mark all-day OT'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
      expect(find.text('All-day overtime saved'), findsOneWidget);
      expect(find.text('All-day OT'), findsOneWidget);
      expect(find.textContaining('1h overtime'), findsOneWidget);
      expect(find.text('Clear all-day OT'), findsOneWidget);
      expect(
        (await tester.runAsync(db.readAll))!
            .workPolicy
            .overtimeDates[dayKey(day1)]
            ?.allDay,
        isTrue,
      );
      await tester.tap(find.byTooltip('Dismiss message'));
      await tester.pumpAndSettle();

      // Selecting both sessions (1 marked, 1 unmarked) shows Mark all-day OT again.
      await tester.tap(find.text('Select visible'));
      await tester.pumpAndSettle();
      expect(find.text('Mark all-day OT'), findsOneWidget);
      await tester.tap(find.text('Mark all-day OT'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
      final markedData = (await tester.runAsync(db.readAll))!;
      expect(markedData.workPolicy.overtimeDates[dayKey(day1)]?.allDay, isTrue);
      expect(markedData.workPolicy.overtimeDates[dayKey(day2)]?.allDay, isTrue);
      expect(find.text('All-day OT'), findsNWidgets(2));
      expect(find.text('Clear all-day OT'), findsOneWidget);
      await tester.tap(find.byTooltip('Dismiss message'));
      await tester.pumpAndSettle();

      // Clearing removes both all-day OT rules and row badges.
      await tester.tap(find.text('Clear all-day OT'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
      final clearedData = (await tester.runAsync(db.readAll))!;
      expect(clearedData.workPolicy.overtimeDates, isEmpty);
      expect(find.text('All-day OT'), findsNothing);
      expect(find.text('Mark all-day OT'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'Selection bar compacts and freezes as a floating overlay when scrolled down',
    (tester) async {
      tester.view.physicalSize = const Size(320, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final baseDay = DateTime(2026, 10, 1, 9, 0);
      final sessions = [
        for (var i = 0; i < 20; i++)
          Session(
            id: 'f-$i',
            day: dayKey(baseDay.add(Duration(days: i))),
            kind: 'Work',
            started: baseDay.add(Duration(days: i)).millisecondsSinceEpoch,
            ended: baseDay
                .add(Duration(days: i, hours: 2))
                .millisecondsSinceEpoch,
            note: 'Floating test $i',
          ),
      ];
      final data = AppData(sessions, [], [], {});

      await tester.pumpWidget(
        ProviderScope(
          overrides: [databaseProvider.overrideWithValue(db)],
          child: MaterialApp(
            theme: Design.theme(true),
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(320, 720),
                padding: EdgeInsets.only(top: 12, bottom: 24),
                viewPadding: EdgeInsets.only(top: 12, bottom: 24),
                textScaler: TextScaler.linear(1.3),
                disableAnimations: true,
              ),
              child: Scaffold(body: HistoryScreen(data: data)),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Long-press the newest visible session to enter selection mode inline.
      await tester.longPress(find.text('Floating test 19'));
      await tester.pumpAndSettle();
      expect(find.text('1 selected'), findsOneWidget);
      expect(find.byType(Surface), findsNothing);
      final inlineDy = tester.getTopLeft(find.text('1 selected')).dy;
      expect(inlineDy, greaterThan(120));

      // Scroll down far past the inline selection bar.
      final scrollable = tester.state<ScrollableState>(
        find.byType(Scrollable).first,
      );
      scrollable.position.jumpTo(520);
      await tester.pumpAndSettle();

      // Selection bar should now be frozen below the top Calendar/Settings row with zero Surface wrapper.
      expect(find.text('1 selected'), findsOneWidget);
      expect(find.byType(Surface), findsNothing);
      final floatingDy = tester.getTopLeft(find.text('1 selected')).dy;
      expect(floatingDy, greaterThanOrEqualTo(64));
      expect(floatingDy, lessThan(120));

      // Actions stay interactive while scrolled.
      await tester.tap(find.text('Select visible'));
      await tester.pumpAndSettle();
      expect(find.text('20 selected'), findsOneWidget);
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(find.text('20 selected'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  test('readAll and watchAll return sessions sorted by date descending, not insertion order', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final newer = DateTime(2026, 12, 20, 9, 0);
    final older = DateTime(2026, 12, 10, 9, 0);
    await db
        .into(db.sessions)
        .insert(
          Session(
            id: 'inserted-first',
            day: dayKey(newer),
            kind: 'Work',
            started: newer.millisecondsSinceEpoch,
            ended: newer.add(const Duration(hours: 2)).millisecondsSinceEpoch,
            note: 'Newer date',
          ),
        );
    await db
        .into(db.sessions)
        .insert(
          Session(
            id: 'inserted-second-older',
            day: dayKey(older),
            kind: 'Work',
            started: older.millisecondsSinceEpoch,
            ended: older.add(const Duration(hours: 2)).millisecondsSinceEpoch,
            note: 'Older date backdated',
          ),
        );
    final middle = DateTime(2026, 12, 15, 9, 0);
    await db
        .into(db.sessions)
        .insert(
          Session(
            id: 'inserted-third-middle',
            day: dayKey(middle),
            kind: 'Work',
            started: middle.millisecondsSinceEpoch,
            ended: middle.add(const Duration(hours: 2)).millisecondsSinceEpoch,
            note: 'Middle date',
          ),
        );

    final read = await db.readAll();
    expect(read.sessions.map((s) => s.id).toList(), [
      'inserted-first',
      'inserted-third-middle',
      'inserted-second-older',
    ]);
    final streamed = await db.watchAll().first;
    expect(streamed.sessions.map((s) => s.id).toList(), [
      'inserted-first',
      'inserted-third-middle',
      'inserted-second-older',
    ]);
  });
}
