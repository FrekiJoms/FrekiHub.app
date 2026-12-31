import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freki_hub/data.dart';

void main() {
  test('Selective backup exports only requested domains and partial restore preserves others', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    final start = DateTime(2026, 12, 10, 9, 0).millisecondsSinceEpoch;
    await db
        .into(db.sessions)
        .insert(
          Session(
            id: 's1',
            day: '2026-12-10',
            kind: 'Work',
            started: start,
            ended: start + 3600000,
            note: 'Original session',
          ),
        );
    await db
        .into(db.entries)
        .insert(
          const Entry(
            id: 'e1',
            day: '2026-12-10',
            kind: 'expense',
            amount: 15000,
            currency: 'PHP',
            category: 'Food',
            method: 'Cash',
            note: 'Original meal',
          ),
        );
    await db
        .into(db.rules)
        .insert(
          const Rule(
            id: 'r1',
            title: 'Rent',
            kind: 'expense',
            amount: 500000,
            currency: 'PHP',
            quantity: 1,
            basis: 'fixed',
            cadence: 'monthly',
            start: '2026-12-01',
            category: 'Home',
            method: 'Cash',
            position: 0,
          ),
        );
    await db.addActivity({
      'id': 'log1',
      'time': start,
      'action': 'clock_in',
      'title': 'Original log',
      'location': 'Office',
    });
    await db.pref('theme', 'dark');
    await db.pref('uiStyle', 'liquid_glass');
    await db.pref('currency', 'PHP');
    await db.pref('activityLogging', 'true');
    await db.pref('overtimeBatchName:b1', 'Dec OT');

    // Export sessions-only backup.
    final sessionsBackup = await db.backup(domains: {BackupDomain.sessions});
    final sessionsJson = jsonDecode(sessionsBackup) as Map<String, dynamic>;
    expect(sessionsJson['format'], 'frekihub');
    expect(sessionsJson['version'], 1);
    expect(sessionsJson['scope'], 'sessions');
    expect(sessionsJson['domains'], ['sessions']);
    expect((sessionsJson['sessions'] as List).length, 1);
    expect(sessionsJson['entries'], isEmpty);
    expect(sessionsJson['rules'], isEmpty);
    expect(sessionsJson['activityLogs'], isEmpty);
    expect(Map<String, String>.from(sessionsJson['preferences'] as Map).keys, [
      'overtimeBatchName:b1',
    ]);

    final sessionsSummary = await db.inspectBackup(sessionsBackup);
    expect(sessionsSummary.isFull, isFalse);
    expect(sessionsSummary.domains, {BackupDomain.sessions});
    expect(sessionsSummary.sessionsCount, 1);
    expect(sessionsSummary.entriesCount, 0);

    // Export finance-only backup.
    final financeBackup = await db.backup(domains: {BackupDomain.finance});
    final financeJson = jsonDecode(financeBackup) as Map<String, dynamic>;
    expect(financeJson['scope'], 'finance');
    expect(financeJson['domains'], ['finance']);
    expect(financeJson['sessions'], isEmpty);
    expect((financeJson['entries'] as List).length, 1);
    expect((financeJson['rules'] as List).length, 1);
    expect(Map<String, String>.from(financeJson['preferences'] as Map), {
      'currency': 'PHP',
    });

    // Mutate ALL domains in DB so we can verify selective restore only replaces its own.
    await db
        .into(db.sessions)
        .insert(
          Session(
            id: 's2',
            day: '2026-12-11',
            kind: 'Study',
            started: start + 86400000,
            ended: start + 90000000,
            note: 'Extra session',
          ),
        );
    await db
        .into(db.entries)
        .insert(
          const Entry(
            id: 'e2',
            day: '2026-12-11',
            kind: 'income',
            amount: 250000,
            currency: 'PHP',
            category: 'Salary',
            method: 'Cash',
            note: 'Keep me',
          ),
        );
    await db.addActivity({
      'id': 'log2',
      'time': start + 86400000,
      'action': 'purchase',
      'title': 'Keep this log',
      'location': 'Shop',
    });
    await db.pref('theme', 'light');
    await db.pref('currency', 'USD');

    // Restore sessions-only: sessions revert to [s1], while finance/logs/settings remain intact.
    await db.restore(sessionsBackup);
    final afterSessions = await db.readAll();
    expect(afterSessions.sessions.map((s) => s.id), ['s1']);
    expect(afterSessions.entries.map((e) => e.id).toSet(), {'e1', 'e2'});
    expect(afterSessions.rules.map((r) => r.id), ['r1']);
    expect(afterSessions.prefs['theme'], 'light');
    expect(afterSessions.prefs['currency'], 'USD');
    expect(afterSessions.prefs['overtimeBatchName:b1'], 'Dec OT');
    final logsAfterSessions = await db
        .customSelect('SELECT id FROM activity_logs')
        .get();
    expect(
      logsAfterSessions.map((r) => r.read<String>('id')).toSet(),
      containsAll(['log1', 'log2']),
    );

    // Restore finance-only: finance reverts to [e1] + PHP, while sessions/logs/settings remain intact.
    await db.restore(financeBackup);
    final afterFinance = await db.readAll();
    expect(afterFinance.sessions.map((s) => s.id), ['s1']);
    expect(afterFinance.entries.map((e) => e.id), ['e1']);
    expect(afterFinance.rules.map((r) => r.id), ['r1']);
    expect(afterFinance.prefs['theme'], 'light');
    expect(afterFinance.prefs['currency'], 'PHP');
    final logsAfterFinance = await db
        .customSelect('SELECT id FROM activity_logs')
        .get();
    expect(
      logsAfterFinance.map((r) => r.read<String>('id')).toSet(),
      containsAll(['log1', 'log2']),
    );
  });
}
