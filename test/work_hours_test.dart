import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:freki_hub/data.dart';
import 'package:freki_hub/design.dart';
import 'package:freki_hub/rule_language.dart';
import 'package:freki_hub/screens.dart';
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
    expect(find.text('Hours'), findsOneWidget);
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
      expect(
        await db.setOvertimeBatchStatus(id, OvertimeStatus.filed),
        isFalse,
      );
      expect(
        await db.setOvertimeBatchStatus(id, OvertimeStatus.received),
        isFalse,
      );
      await db.delete(db.entries).go();
      await expectLater(db.recordOvertimeIncome(id, entry), throwsStateError);
      await db.delete(db.sessions).go();
      expect((await db.readWorkHours()).sessions, isEmpty);
      expect((await db.readWorkHours()).batches.single.id, id);
    },
  );
}
