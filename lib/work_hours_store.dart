part of 'data.dart';

class WorkHoursBook {
  const WorkHoursBook({this.sessions = const {}, this.batches = const []});

  final Map<String, SessionHour> sessions;
  final List<OvertimeBatch> batches;

  static String paymentKey(String id) => 'overtime:$id';
  static String nameKey(String id) => 'overtimeBatchName:$id';

  Iterable<Session> members(String id, Iterable<Session> records) =>
      records.where((s) => sessions[s.id]?.batchId == id);

  static WorkHoursBook restore(
    Map<String, dynamic> raw,
    List<Session> records,
    List<Entry> entries,
    Map<String, String> prefs,
  ) {
    WorkPolicy.decode(prefs[WorkPolicy.preference]);
    final batchById = <String, OvertimeBatch>{};
    final sessionById = <String, SessionHour>{};
    final entryByOccurrence = {
      for (final entry in entries) entry.occurrence: entry,
    };
    final recordIds = records.map((s) => s.id).toSet();
    for (final item in raw['overtimeBatches'] as List? ?? const []) {
      final batch = OvertimeBatch.fromJson(
        Map<String, dynamic>.from(item as Map),
      );
      WorkPolicy.decode(batch.policy);
      final payment = entryByOccurrence[paymentKey(batch.id)];
      if (batch.id.isEmpty ||
          batchById.containsKey(batch.id) ||
          batch.created < 0 ||
          batch.created > maxRecordEpoch ||
          !OvertimeStatus.values.any((s) => s.name == batch.status) ||
          payment != null &&
              (!batch.paymentRecorded || payment.kind != 'income')) {
        throw const FormatException('Invalid overtime batch in backup.');
      }
      batchById[batch.id] = batch;
    }
    for (final item in raw['sessionHours'] as List? ?? const []) {
      final hours = SessionHour.fromJson(
        Map<String, dynamic>.from(item as Map),
      );
      if (!recordIds.contains(hours.sessionId) ||
          sessionById.containsKey(hours.sessionId) ||
          hours.batchId != null && !batchById.containsKey(hours.batchId) ||
          !OvertimeStatus.values.any((s) => s.name == hours.status)) {
        throw const FormatException('Invalid session hours in backup.');
      }
      _validateWorkMinutes(hours.breakMinutes, hours.adjustmentMinutes);
      sessionById[hours.sessionId] = hours;
    }
    return WorkHoursBook(
      sessions: sessionById,
      batches: batchById.values.toList(),
    );
  }
}

void _validateWorkMinutes(int? breakMinutes, int adjustment) {
  if (breakMinutes != null && (breakMinutes < 0 || breakMinutes > 1440) ||
      adjustment.abs() > 1440) {
    throw const FormatException(
      'Use a break of 0–1440 and an adjustment of ±1440 minutes.',
    );
  }
}

extension WorkHoursStorage on AppDatabase {
  Future<WorkPolicy> _savedWorkPolicy() async {
    final saved = await (select(
      preferences,
    )..where((p) => p.key.equals(WorkPolicy.preference))).getSingleOrNull();
    return WorkPolicy.decode(saved?.value);
  }

  Future<void> saveWorkPolicy(WorkPolicy policy) => transaction(() async {
    final current = await _savedWorkPolicy();
    await pref(
      WorkPolicy.preference,
      policy.encode(dates: current.overtimeDates),
    );
  });

  Future<void> _syncUnpaidBatchesForDays(Set<String> affectedDays) async {
    if (affectedDays.isEmpty) return;
    final globalPolicy = await _savedWorkPolicy();
    final all = await readAll();
    for (final b in all.work.batches) {
      if (b.paymentRecorded) continue;
      final members = all.work.members(b.id, all.sessions).toList();
      final matchedDays = {
        for (final m in members)
          if (affectedDays.contains(m.day)) m.day,
      };
      if (matchedDays.isEmpty) continue;
      final frozen = WorkPolicy.decode(b.policy);
      final updatedDates = {...frozen.overtimeDates};
      for (final d in matchedDays) {
        final rule = globalPolicy.overtimeDates[d];
        if (rule != null) {
          updatedDates[d] = rule;
        } else {
          updatedDates.remove(d);
        }
      }
      final nextPolicy = frozen.encode(dates: updatedDates);
      if (nextPolicy != b.policy) {
        await (update(overtimeBatches)..where((row) => row.id.equals(b.id)))
            .write(OvertimeBatchesCompanion(policy: Value(nextPolicy)));
      }
      final nextLedger = WorkLedger.calculate(
        all.sessions,
        all.work.sessions,
        WorkPolicy.decode(nextPolicy),
      );
      final droppedIds = [
        for (final m in members)
          if (matchedDays.contains(m.day) &&
              (nextLedger.bySession[m.id]?.overtime ?? 0) <= 0)
            m.id,
      ];
      if (droppedIds.isNotEmpty) {
        await (update(sessionHours)..where(
              (s) => s.batchId.equals(b.id) & s.sessionId.isIn(droppedIds),
            ))
            .write(const SessionHoursCompanion(batchId: Value(null)));
        final remaining = await (select(
          sessionHours,
        )..where((s) => s.batchId.equals(b.id))).get();
        if (remaining.isEmpty) {
          await (delete(
            overtimeBatches,
          )..where((row) => row.id.equals(b.id))).go();
          await (delete(
            preferences,
          )..where((p) => p.key.equals(WorkHoursBook.nameKey(b.id)))).go();
        }
      }
    }
  }

  Future<void> saveOvertimeDate(OvertimeDate date, {String? previousDay}) =>
      transaction(() async {
        final policy = await _savedWorkPolicy();
        final dates = {...policy.overtimeDates};
        if (previousDay != null && dates.remove(previousDay) == null) {
          throw StateError('This overtime date no longer exists.');
        }
        if (dates.containsKey(date.day)) {
          throw StateError(
            'This date already has an overtime rule. Open it to edit.',
          );
        }
        dates[date.day] = date;
        await pref(WorkPolicy.preference, policy.encode(dates: dates));
        await _syncUnpaidBatchesForDays({date.day, ?previousDay});
      });

  Future<bool> removeOvertimeDate(String day) => transaction(() async {
    final policy = await _savedWorkPolicy();
    final dates = {...policy.overtimeDates};
    if (dates.remove(day) == null) return false;
    await pref(WorkPolicy.preference, policy.encode(dates: dates));
    await _syncUnpaidBatchesForDays({day});
    return true;
  });

  Future<int> setAllDayOvertimeDates(
    Iterable<String> days, {
    required bool enabled,
  }) => transaction(() async {
    final policy = await _savedWorkPolicy();
    final dates = {...policy.overtimeDates};
    var changed = 0;
    for (final raw in days) {
      final day = raw.trim();
      if (day.isEmpty) continue;
      if (enabled) {
        final existing = dates[day];
        if (existing == null || !existing.allDay) {
          dates[day] = OvertimeDate(day);
          changed++;
        }
      } else if (dates.remove(day) != null) {
        changed++;
      }
    }
    if (changed > 0) {
      await pref(WorkPolicy.preference, policy.encode(dates: dates));
    }
    return changed;
  });

  Future<WorkHoursBook> readWorkHours() async => WorkHoursBook(
    sessions: {
      for (final s in await select(sessionHours).get()) s.sessionId: s,
    },
    batches: await (select(
      overtimeBatches,
    )..orderBy([(batch) => OrderingTerm.desc(batch.created)])).get(),
  );

  Stream<WorkHoursBook> watchWorkHours() => customSelect(
    'SELECT 1',
    readsFrom: {overtimeBatches, sessionHours},
  ).watch().asyncMap((_) => transaction(readWorkHours));

  Future<void> saveSessionHours(
    String id,
    int? breakMinutes,
    int adjustment,
    OvertimeStatus status,
  ) => transaction(() async {
    _validateWorkMinutes(breakMinutes, adjustment);
    final current = await (select(
      sessions,
    )..where((s) => s.id.equals(id))).getSingleOrNull();
    if (current == null || !WorkLedger.complete(current)) {
      throw StateError('Finish this session before editing its hours.');
    }
    final existing = await (select(
      sessionHours,
    )..where((s) => s.sessionId.equals(id))).getSingleOrNull();
    await into(sessionHours).insertOnConflictUpdate(
      SessionHour(
        sessionId: id,
        breakMinutes: breakMinutes,
        adjustmentMinutes: adjustment,
        status: status.name,
        batchId: existing?.batchId,
      ),
    );
  });

  Future<void> renameOvertimeBatch(String id, String name) =>
      transaction(() async {
        await _overtimeBatch(id);
        final trimmed = name.trim();
        if (trimmed.length > 60) {
          throw const FormatException(
            'Batch name must be 60 characters or fewer.',
          );
        }
        if (trimmed.isEmpty) {
          await (delete(
            preferences,
          )..where((p) => p.key.equals(WorkHoursBook.nameKey(id)))).go();
        } else {
          await pref(WorkHoursBook.nameKey(id), trimmed);
        }
      });

  Future<String> createOvertimeBatch(
    Set<String> ids, {
    String? name,
  }) => transaction(() async {
    final trimmedName = name?.trim();
    if (trimmedName != null && trimmedName.length > 60) {
      throw const FormatException('Batch name must be 60 characters or fewer.');
    }
    final all = await readAll();
    if (ids.isEmpty ||
        ids.any(
          (id) =>
              (all.workLedger.bySession[id]?.overtime ?? 0) <= 0 ||
              all.work.sessions[id]?.batchId != null,
        )) {
      throw StateError('Select overtime sessions that are available to group.');
    }
    final id = newId();
    await into(overtimeBatches).insert(
      OvertimeBatch(
        id: id,
        created: DateTime.now().millisecondsSinceEpoch,
        status: OvertimeStatus.pending.name,
        policy: all.workPolicy.encode(),
        paymentRecorded: false,
      ),
    );
    if (trimmedName != null && trimmedName.isNotEmpty) {
      await pref(WorkHoursBook.nameKey(id), trimmedName);
    }
    await batch((writer) {
      for (final sessionId in ids) {
        writer.insert(
          sessionHours,
          SessionHoursCompanion.insert(
            sessionId: sessionId,
            batchId: Value(id),
          ),
          onConflict: DoUpdate(
            (_) => SessionHoursCompanion(batchId: Value(id)),
          ),
        );
      }
    });
    return id;
  });

  Future<bool> setOvertimeBatchStatus(String id, OvertimeStatus status) =>
      transaction(() async {
        final batch = await _overtimeBatch(id);
        if (batch.paymentRecorded) {
          throw StateError('This batch already has a recorded payment.');
        }
        await (update(overtimeBatches)..where((b) => b.id.equals(id))).write(
          OvertimeBatchesCompanion(status: Value(status.name)),
        );
        return status == OvertimeStatus.received;
      });

  Future<void> dissolveOvertimeBatch(String id) => transaction(() async {
    final batch = await _overtimeBatch(id);
    if (batch.paymentRecorded) {
      throw StateError('This batch already has a recorded payment.');
    }
    await (update(sessionHours)..where((s) => s.batchId.equals(id))).write(
      const SessionHoursCompanion(batchId: Value(null)),
    );
    await (delete(overtimeBatches)..where((b) => b.id.equals(id))).go();
    await (delete(
      preferences,
    )..where((p) => p.key.equals(WorkHoursBook.nameKey(id)))).go();
  });

  Future<void> addSessionsToOvertimeBatch(
    String batchId,
    Set<String> ids,
  ) => transaction(() async {
    final b = await _overtimeBatch(batchId);
    if (b.paymentRecorded) {
      throw StateError('This batch already has a recorded payment.');
    }
    final all = await readAll();
    if (ids.isEmpty ||
        ids.any(
          (id) =>
              (all.workLedger.bySession[id]?.overtime ?? 0) <= 0 ||
              all.work.sessions[id]?.batchId != null,
        )) {
      throw StateError('Select overtime sessions that are available to add.');
    }
    final frozenPolicy = WorkPolicy.decode(b.policy);
    final frozenLedger = WorkLedger.calculate(
      all.sessions,
      all.work.sessions,
      frozenPolicy,
    );
    final updatedDates = {...frozenPolicy.overtimeDates};
    var policyChanged = false;
    for (final sessionId in ids) {
      final session = all.sessions.where((s) => s.id == sessionId).firstOrNull;
      if (session == null) continue;
      final currentRule = all.workPolicy.overtimeDates[session.day];
      final needsRule =
          currentRule != null &&
          (!updatedDates.containsKey(session.day) ||
              (frozenLedger.bySession[sessionId]?.overtime ?? 0) <= 0);
      final needsWeekdayRule =
          currentRule == null &&
          all.workPolicy.overtimeWeekdays.contains(
            calendarDate(session.day).weekday,
          ) &&
          (frozenLedger.bySession[sessionId]?.overtime ?? 0) <= 0;
      if (needsRule) {
        updatedDates[session.day] = currentRule;
        policyChanged = true;
      } else if (needsWeekdayRule) {
        updatedDates[session.day] = OvertimeDate(session.day);
        policyChanged = true;
      }
    }
    if (policyChanged) {
      await (update(
        overtimeBatches,
      )..where((row) => row.id.equals(batchId))).write(
        OvertimeBatchesCompanion(
          policy: Value(frozenPolicy.encode(dates: updatedDates)),
        ),
      );
    }
    await batch((writer) {
      for (final sessionId in ids) {
        writer.insert(
          sessionHours,
          SessionHoursCompanion.insert(
            sessionId: sessionId,
            batchId: Value(batchId),
          ),
          onConflict: DoUpdate(
            (_) => SessionHoursCompanion(batchId: Value(batchId)),
          ),
        );
      }
    });
  });

  Future<bool> removeSessionsFromOvertimeBatch(
    String batchId,
    Set<String> ids,
  ) => transaction(() async {
    final b = await _overtimeBatch(batchId);
    if (b.paymentRecorded) {
      throw StateError('This batch already has a recorded payment.');
    }
    if (ids.isEmpty) return false;
    await (update(sessionHours)
          ..where((s) => s.batchId.equals(batchId) & s.sessionId.isIn(ids)))
        .write(const SessionHoursCompanion(batchId: Value(null)));
    final remaining = await (select(
      sessionHours,
    )..where((s) => s.batchId.equals(batchId))).get();
    if (remaining.isEmpty) {
      await (delete(
        overtimeBatches,
      )..where((row) => row.id.equals(batchId))).go();
      await (delete(
        preferences,
      )..where((p) => p.key.equals(WorkHoursBook.nameKey(batchId)))).go();
      return true;
    }
    return false;
  });

  Future<void> updateBatchSessionOvertime(
    String batchId,
    String sessionId, {
    required int startMinute,
    required int endMinute,
    bool startChanged = true,
  }) => transaction(() async {
    if (startMinute < 0 || endMinute > 1440 || startMinute >= endMinute) {
      throw const FormatException(
        'End time must be after start on the same date.',
      );
    }
    final b = await _overtimeBatch(batchId);
    if (b.paymentRecorded) {
      throw StateError('This batch already has a recorded payment.');
    }
    final link = await (select(
      sessionHours,
    )..where((s) => s.sessionId.equals(sessionId))).getSingleOrNull();
    if (link?.batchId != batchId) {
      throw StateError('This session is not in this batch.');
    }
    final session = await (select(
      sessions,
    )..where((s) => s.id.equals(sessionId))).getSingleOrNull();
    if (session == null || !WorkLedger.complete(session)) {
      throw StateError('Finish this session before editing its overtime.');
    }
    final localStart = DateTime.fromMillisecondsSinceEpoch(session.started);
    final sessionStartMin = dayKey(localStart) == session.day
        ? localStart.hour * 60 + localStart.minute
        : 0;
    if (startMinute < sessionStartMin) {
      throw const FormatException(
        'Overtime start cannot be earlier than session clock-in.',
      );
    }
    final dayDate = calendarDate(session.day);
    final newEndEpoch = DateTime(
      dayDate.year,
      dayDate.month,
      dayDate.day,
      endMinute ~/ 60,
      endMinute % 60,
    ).millisecondsSinceEpoch;
    if (newEndEpoch <= session.started) {
      throw const FormatException('End time must be after session clock-in.');
    }
    await (update(sessions)..where((s) => s.id.equals(sessionId))).write(
      SessionsCompanion(ended: Value(newEndEpoch)),
    );
    if (startChanged) {
      final cutoffRule = OvertimeDate(
        session.day,
        startMinute: startMinute,
        endMinute: 1440,
      );
      final frozenPolicy = WorkPolicy.decode(b.policy);
      final updatedBatchDates = {
        ...frozenPolicy.overtimeDates,
        session.day: cutoffRule,
      };
      await (update(
        overtimeBatches,
      )..where((row) => row.id.equals(batchId))).write(
        OvertimeBatchesCompanion(
          policy: Value(frozenPolicy.encode(dates: updatedBatchDates)),
        ),
      );
      final globalPolicy = await _savedWorkPolicy();
      final updatedGlobalDates = {
        ...globalPolicy.overtimeDates,
        session.day: cutoffRule,
      };
      await pref(
        WorkPolicy.preference,
        globalPolicy.encode(dates: updatedGlobalDates),
      );
    }
  });

  Future<OvertimeBatch> _overtimeBatch(String id) async {
    final batch = await (select(
      overtimeBatches,
    )..where((b) => b.id.equals(id))).getSingleOrNull();
    if (batch == null) {
      throw StateError('This overtime batch no longer exists.');
    }
    return batch;
  }

  Future<void> recordOvertimeIncome(String id, Entry entry) =>
      transaction(() async {
        final batch = await _overtimeBatch(id);
        if (batch.paymentRecorded) {
          throw StateError('Overtime income was already recorded.');
        }
        if (batch.status != OvertimeStatus.received.name) {
          throw StateError('Set the batch to Received first.');
        }
        validateRecordAmount(entry.amount);
        await into(entries).insert(
          entry.copyWith(
            kind: 'income',
            occurrence: Value(WorkHoursBook.paymentKey(id)),
          ),
        );
        await (update(overtimeBatches)..where((b) => b.id.equals(id))).write(
          const OvertimeBatchesCompanion(paymentRecorded: Value(true)),
        );
      });
}
