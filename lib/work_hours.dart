part of 'data.dart';

enum OvertimeStatus {
  pending('Pending'),
  submitted('Submitted'),
  filed('Filed'),
  received('Received');

  const OvertimeStatus(this.label);
  final String label;
}

enum WorkEligibility { workAndOjt, workOnly, all, off }

enum OvertimeBasis { both, cutoff, daily }

class OvertimeDate {
  OvertimeDate(this.day, {this.startMinute, this.endMinute}) {
    final date = DateTime.tryParse(day);
    final start = startMinute, end = endMinute;
    if (date == null ||
        !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(day) ||
        dayKey(date) != day) {
      throw const FormatException('Choose a valid overtime date.');
    }
    if ((start != null || end != null) &&
        (start == null ||
            end == null ||
            start < 0 ||
            end > 1440 ||
            start >= end)) {
      throw const FormatException(
        'End time must be after start on the same date.',
      );
    }
  }

  final String day;
  final int? startMinute, endMinute;
  bool get allDay => startMinute == null;

  Map<String, Object?> toJson() => {
    'day': day,
    if (!allDay) 'start': startMinute,
    if (!allDay) 'end': endMinute,
  };

  static Map<String, OvertimeDate> _decode(Object? source) {
    if (source == null) return const {};
    if (source is! List) throw const FormatException('Invalid overtime dates.');
    final dates = <String, OvertimeDate>{};
    for (final raw in source) {
      if (raw is! Map ||
          raw['day'] is! String ||
          raw['start'] != null && raw['start'] is! int ||
          raw['end'] != null && raw['end'] is! int) {
        throw const FormatException('Invalid overtime date.');
      }
      final date = OvertimeDate(
        raw['day'] as String,
        startMinute: raw['start'] as int?,
        endMinute: raw['end'] as int?,
      );
      if (dates.containsKey(date.day)) {
        throw const FormatException('Overtime dates must be unique.');
      }
      dates[date.day] = date;
    }
    return Map.unmodifiable(dates);
  }
}

class WorkPolicy {
  const WorkPolicy({
    this.standard = 480,
    this.cutoff = 960,
    this.breakMinutes = 60,
    this.eligibility = WorkEligibility.workAndOjt,
    this.basis = OvertimeBasis.both,
    this.grace = 0,
    this.threshold = 0,
    this.rounding = 1,
    this.hourlyRate = 0,
    this.hourlyRateCurrency,
    this.overtimeDates = const {},
    this.overtimeWeekdays = const {},
  });

  static const preference = 'workHoursPolicy';
  final int standard,
      cutoff,
      breakMinutes,
      grace,
      threshold,
      rounding,
      hourlyRate;
  final String? hourlyRateCurrency;
  final WorkEligibility eligibility;
  final OvertimeBasis basis;
  final Map<String, OvertimeDate> overtimeDates;
  final Set<int> overtimeWeekdays;

  int estimatedPay(int overtimeMilliseconds) {
    if (hourlyRate <= 0 || overtimeMilliseconds <= 0) return 0;
    final estimate =
        (BigInt.from(hourlyRate) * BigInt.from(overtimeMilliseconds) +
            BigInt.from(Duration.millisecondsPerHour ~/ 2)) ~/
        BigInt.from(Duration.millisecondsPerHour);
    return estimate > BigInt.from(maxMoneyMinor) ? 0 : estimate.toInt();
  }

  bool includes(String kind) => switch (eligibility) {
    WorkEligibility.workAndOjt => kind == 'OJT' || kind == 'Work',
    WorkEligibility.workOnly => kind == 'Work',
    WorkEligibility.all => true,
    WorkEligibility.off => false,
  };

  String encode({Map<String, OvertimeDate>? dates, Set<int>? weekdays}) {
    final saved = dates ?? overtimeDates;
    final savedWeekdays = (weekdays ?? overtimeWeekdays).toList()..sort();
    return jsonEncode({
      'standard': standard,
      'cutoff': cutoff,
      'break': breakMinutes,
      'eligibility': eligibility.name,
      'basis': basis.name,
      'grace': grace,
      'threshold': threshold,
      'rounding': rounding,
      if (hourlyRate > 0) 'hourlyRate': hourlyRate,
      if (hourlyRate > 0 &&
          hourlyRateCurrency != null &&
          hourlyRateCurrency!.isNotEmpty)
        'hourlyRateCurrency': hourlyRateCurrency,
      if (saved.isNotEmpty)
        'overtimeDates': [
          for (final day in saved.keys.toList()..sort()) saved[day]!.toJson(),
        ],
      if (savedWeekdays.isNotEmpty) 'overtimeWeekdays': savedWeekdays,
    });
  }

  static WorkPolicy decode(String? source) {
    if (source == null) return const WorkPolicy();
    final raw = jsonDecode(source);
    if (raw is! Map) throw const FormatException('Invalid work hours policy.');
    int minutes(String key, int min, int max) {
      final value = raw[key];
      if (value is! int || value < min || value > max) {
        throw const FormatException('Invalid work hours policy.');
      }
      return value;
    }

    final rawRate = raw['hourlyRate'];
    if (rawRate != null &&
        (rawRate is! int || rawRate < 0 || rawRate > maxMoneyMinor)) {
      throw const FormatException('Invalid hourly overtime rate.');
    }
    final rawRateCurrency = raw['hourlyRateCurrency'];
    String? hourlyRateCurrency;
    if (rawRateCurrency != null) {
      if (rawRateCurrency is! String ||
          !currencyDigits.containsKey(rawRateCurrency.trim())) {
        throw const FormatException('Invalid hourly overtime rate currency.');
      }
      hourlyRateCurrency = rawRateCurrency.trim();
    }

    final rawWeekdays = raw['overtimeWeekdays'];
    final overtimeWeekdays = <int>{};
    if (rawWeekdays != null) {
      if (rawWeekdays is! List) {
        throw const FormatException('Invalid overtime weekdays.');
      }
      for (final value in rawWeekdays) {
        if (value is! int ||
            value < DateTime.monday ||
            value > DateTime.sunday) {
          throw const FormatException('Invalid overtime weekdays.');
        }
        overtimeWeekdays.add(value);
      }
    }

    T choice<T extends Enum>(List<T> values, String key) => values.firstWhere(
      (value) => value.name == raw[key],
      orElse: () => throw const FormatException('Invalid overtime rule.'),
    );
    return WorkPolicy(
      standard: minutes('standard', 1, 1440),
      cutoff: minutes('cutoff', 0, 1439),
      breakMinutes: minutes('break', 0, 1440),
      grace: minutes('grace', 0, 1440),
      threshold: minutes('threshold', 0, 1440),
      rounding: minutes('rounding', 1, 60),
      hourlyRate: rawRate as int? ?? 0,
      hourlyRateCurrency: hourlyRateCurrency,
      eligibility: choice(WorkEligibility.values, 'eligibility'),
      basis: choice(OvertimeBasis.values, 'basis'),
      overtimeDates: OvertimeDate._decode(raw['overtimeDates']),
      overtimeWeekdays: Set.unmodifiable(overtimeWeekdays),
    );
  }
}

class WorkTotals {
  const WorkTotals({
    this.gross = 0,
    this.net = 0,
    this.regular = 0,
    this.overtime = 0,
    this.overtimeStart,
    this.overtimeEnd,
  });

  /// Milliseconds. Net includes breaks and adjustments before rounding.
  final int gross, net, regular, overtime;
  final int? overtimeStart, overtimeEnd;
  int get credited => regular + overtime;

  WorkTotals operator +(WorkTotals other) => WorkTotals(
    gross: gross + other.gross,
    net: net + other.net,
    regular: regular + other.regular,
    overtime: overtime + other.overtime,
    overtimeStart: overtimeStart == null
        ? other.overtimeStart
        : other.overtimeStart == null
        ? overtimeStart
        : min(overtimeStart!, other.overtimeStart!),
    overtimeEnd: overtimeEnd == null
        ? other.overtimeEnd
        : other.overtimeEnd == null
        ? overtimeEnd
        : max(overtimeEnd!, other.overtimeEnd!),
  );
}

class WorkLedger {
  WorkLedger._(this.bySession, this.byDay, this._sessionOvertimeByDay);

  final Map<String, WorkTotals> bySession, byDay;
  final Map<String, Map<String, int>> _sessionOvertimeByDay;
  static const _minute = Duration.millisecondsPerMinute;

  static bool complete(Session s) =>
      s.started >= 0 &&
      s.ended != null &&
      s.ended! > s.started &&
      s.ended! <= maxRecordEpoch;

  /// The selected gross covers the union of its own timestamps. Credits are
  /// attributed using the full workday so selecting a subset keeps its hours.
  WorkTotals combined(Iterable<Session> sessions) {
    final selected = {
      for (final s in sessions.where(complete)) s.id: s,
    }.values.toList()..sort(_order);
    var coveredUntil = 0, gross = 0;
    var totals = const WorkTotals();
    for (final s in selected) {
      gross += max(0, s.ended! - max(s.started, coveredUntil));
      coveredUntil = max(coveredUntil, s.ended!);
      totals += bySession[s.id] ?? const WorkTotals();
    }
    return WorkTotals(
      gross: gross,
      net: totals.net,
      regular: totals.regular,
      overtime: totals.overtime,
      overtimeStart: totals.overtimeStart,
      overtimeEnd: totals.overtimeEnd,
    );
  }

  static int _order(Session a, Session b) {
    final start = a.started.compareTo(b.started);
    return start == 0 ? a.id.compareTo(b.id) : start;
  }

  static WorkLedger calculate(
    Iterable<Session> sessions,
    Map<String, SessionHour> settings,
    WorkPolicy policy,
  ) {
    final ordered = {
      for (final s in sessions.where(complete)) s.id: s,
    }.values.toList()..sort(_order);
    final days = <String, List<_WorkSlice>>{};
    final totals = <String, WorkTotals>{
      for (final s in ordered) s.id: const WorkTotals(),
    };
    var coveredUntil = 0;
    for (final s in ordered) {
      var start = max(s.started, coveredUntil);
      coveredUntil = max(coveredUntil, s.ended!);
      final slices = <_WorkSlice>[];
      while (start < s.ended!) {
        final local = DateTime.fromMillisecondsSinceEpoch(start);
        final day = dayKey(local);
        int at(int minute) => DateTime(
          local.year,
          local.month,
          local.day,
          minute ~/ 60,
          minute % 60,
        ).millisecondsSinceEpoch;
        final midnight = at(1440);
        final cut = policy.cutoff + policy.grace;
        final cutoff = cut >= 1440 ? midnight : at(cut);
        final rule = policy.overtimeDates[day];
        final weekdayAllDay =
            rule == null && policy.overtimeWeekdays.contains(local.weekday);
        var before = start < cutoff;
        var end = min(s.ended!, before ? min(cutoff, midnight) : midnight);
        var dateOvertime = (rule?.allDay ?? false) || weekdayAllDay;
        if (rule != null && !rule.allDay) {
          final from = at(rule.startMinute!);
          final until = at(rule.endMinute!);
          before = start < from;
          if (start < from) {
            end = min(min(s.ended!, midnight), from);
          } else if (start < until) {
            dateOvertime = true;
            end = min(min(s.ended!, midnight), until);
          } else {
            end = min(s.ended!, midnight);
          }
        }
        final slice = _WorkSlice(
          s.id,
          start,
          end,
          end - start,
          policy.includes(s.kind),
          before,
          dateOvertime,
        );
        slices.add(slice);
        (days[day] ??= []).add(slice);
        start = end;
      }
      final setting = settings[s.id];
      final customBreak = setting?.breakMinutes;
      if (customBreak != null) {
        _deduct(
          [
            ...slices.where((slice) => slice.beforeCutoff),
            ...slices.where((slice) => !slice.beforeCutoff),
          ],
          customBreak * _minute,
          isBreak: true,
        );
      }
    }

    // Take the default break once per day from eligible pre-cutoff work.
    for (final slices in days.values) {
      final eligible = slices.where((slice) => slice.eligible).toList();
      final explicit = eligible.fold(0, (sum, slice) => sum + slice.breakTaken);
      _deduct(
        eligible.where(
          (s) => s.beforeCutoff && settings[s.id]?.breakMinutes == null,
        ),
        max(0, policy.breakMinutes * _minute - explicit),
        isBreak: true,
      );
    }
    final slicesBySession = <String, List<_WorkSlice>>{};
    for (final slice in days.values.expand((slices) => slices)) {
      if ((settings[slice.id]?.adjustmentMinutes ?? 0) != 0) {
        (slicesBySession[slice.id] ??= []).add(slice);
      }
    }
    for (final entry in slicesBySession.entries) {
      final offset = settings[entry.key]!.adjustmentMinutes * _minute;
      if (offset > 0) {
        entry.value.last.net += offset;
      } else {
        _deduct(entry.value.reversed, -offset);
      }
    }

    final daily = <String, WorkTotals>{};
    final sessionOvertimeByDay = <String, Map<String, int>>{};
    for (final entry in days.entries) {
      final slices = entry.value;
      final eligible = slices.where((slice) => slice.eligible).toList();
      final limit = min(1440, policy.standard + policy.grace) * _minute;
      final hasDateRule =
          policy.overtimeDates.containsKey(entry.key) ||
          policy.overtimeWeekdays.contains(calendarDate(entry.key).weekday);
      var passed = 0;
      var overtime = 0;
      for (final slice in eligible) {
        final before = max(0, passed - limit);
        passed += slice.net;
        final dailyOver = policy.basis == OvertimeBasis.cutoff
            ? 0
            : max(0, passed - limit) - before;
        final cutoffOver =
            policy.basis != OvertimeBasis.daily && !slice.beforeCutoff
            ? slice.net
            : 0;
        slice.overtime = hasDateRule
            ? (slice.dateOvertime ? slice.net : 0)
            : max(dailyOver, cutoffOver);
        overtime += slice.overtime;
      }
      if (!hasDateRule && overtime < policy.threshold * _minute) {
        for (final slice in eligible) {
          slice.overtime = 0;
        }
        overtime = 0;
      }
      final increment = policy.rounding * _minute;
      int round(int time) => (time + increment ~/ 2) ~/ increment * increment;
      final rounded = policy.rounding == 1 ? passed : round(passed);
      final roundedOt = policy.rounding == 1
          ? overtime
          : min(rounded, round(overtime));
      int allocate(int used, int rounded, int available) {
        if (available == 0) return 0;
        if (rounded == available) return used;
        return (BigInt.from(used) *
                BigInt.from(rounded) ~/
                BigInt.from(available))
            .toInt();
      }

      final dailySessions = <String, int>{};
      var netSoFar = 0, otSoFar = 0, allocatedRegular = 0, allocatedOt = 0;
      for (final slice in slices) {
        var regular = slice.net;
        var ot = 0;
        if (slice.eligible) {
          netSoFar += slice.net - slice.overtime;
          otSoFar += slice.overtime;
          final nextRegular = allocate(
            netSoFar,
            rounded - roundedOt,
            passed - overtime,
          );
          final nextOt = allocate(otSoFar, roundedOt, overtime);
          regular = nextRegular - allocatedRegular;
          ot = nextOt - allocatedOt;
          allocatedRegular = nextRegular;
          allocatedOt = nextOt;
        }
        int? sliceOtStart, sliceOtEnd;
        if (ot > 0 && slice.overtime > 0) {
          if (slice.overtime >= slice.net) {
            sliceOtStart = slice.startMs;
            sliceOtEnd = slice.endMs;
          } else {
            sliceOtEnd = slice.endMs;
            sliceOtStart = max(slice.startMs, slice.endMs - slice.overtime);
          }
        }
        final value = WorkTotals(
          gross: slice.gross,
          net: slice.net,
          regular: regular,
          overtime: ot,
          overtimeStart: sliceOtStart,
          overtimeEnd: sliceOtEnd,
        );
        totals[slice.id] = totals[slice.id]! + value;
        dailySessions.update(
          slice.id,
          (previous) => previous + ot,
          ifAbsent: () => ot,
        );
        if (slice.eligible) {
          daily[entry.key] = (daily[entry.key] ?? const WorkTotals()) + value;
        }
      }
      sessionOvertimeByDay[entry.key] = dailySessions;
    }
    return WorkLedger._(
      Map.unmodifiable(totals),
      Map.unmodifiable(daily),
      sessionOvertimeByDay,
    );
  }

  static void _deduct(
    Iterable<_WorkSlice> slices,
    int amount, {
    bool isBreak = false,
  }) {
    for (final slice in slices) {
      if (amount == 0) break;
      final applied = min(slice.net, amount);
      slice.net -= applied;
      if (isBreak) slice.breakTaken += applied;
      amount -= applied;
    }
  }
}

class _WorkSlice {
  _WorkSlice(
    this.id,
    this.startMs,
    this.endMs,
    this.gross,
    this.eligible,
    this.beforeCutoff,
    this.dateOvertime,
  ) : net = gross;
  final String id;
  final int startMs, endMs;
  final int gross;
  final bool eligible, beforeCutoff, dateOvertime;
  int net, breakTaken = 0, overtime = 0;
}
