part of 'screens.dart';

enum _OvertimeTab { dates, batches, policy }

Future<void> _openOvertime(BuildContext context, AppData data) =>
    Navigator.of(context).push<void>(
      PageRouteBuilder<void>(
        transitionDuration: Motion.duration(context),
        reverseTransitionDuration: Motion.duration(context, 170),
        pageBuilder: (context, animation, secondaryAnimation) =>
            _OvertimeScreen(data),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: Motion.curve,
          );
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0.05, 0),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );

Future<bool?> _openCreateBatch(BuildContext context, AppData data) =>
    Navigator.of(context).push<bool>(
      PageRouteBuilder<bool>(
        transitionDuration: Motion.duration(context),
        reverseTransitionDuration: Motion.duration(context, 170),
        pageBuilder: (context, animation, secondaryAnimation) =>
            _CreateOvertimeBatchScreen(data),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: Motion.curve,
          );
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0.05, 0),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );

Future<bool?> _openAddToBatch(
  BuildContext context,
  AppData data,
  String batchId,
) => Navigator.of(context).push<bool>(
  PageRouteBuilder<bool>(
    transitionDuration: Motion.duration(context),
    reverseTransitionDuration: Motion.duration(context, 170),
    pageBuilder: (context, animation, secondaryAnimation) =>
        _CreateOvertimeBatchScreen(data, existingBatchId: batchId),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(parent: animation, curve: Motion.curve);
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0.05, 0),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
  ),
);

Future<void> _openAddOvertimeDate(BuildContext context, AppData data) =>
    Navigator.of(context).push<void>(
      PageRouteBuilder<void>(
        transitionDuration: Motion.duration(context),
        reverseTransitionDuration: Motion.duration(context, 170),
        pageBuilder: (context, animation, secondaryAnimation) =>
            _AddOvertimeDateScreen(data),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: Motion.curve,
          );
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0.05, 0),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );

String _overtimeDayLabel(String day) =>
    DateFormat('EEE, d MMM yyyy').format(calendarDate(day));

String _overtimeShortDay(String day) =>
    DateFormat('d MMM yyyy').format(calendarDate(day));

String _overtimeTimeLabel(AppData data, int minutes) => minutes == 1440
    ? 'Midnight'
    : DateFormat(data.prefs['clockFormat'] == '12' ? 'h:mm a' : 'HH:mm')
          .format(DateTime.utc(2000, 1, 1, minutes ~/ 60, minutes % 60));

class _RecordedDateOption {
  const _RecordedDateOption({
    required this.day,
    required this.count,
    required this.summary,
  });

  final String day;
  final int count;
  final String summary;
}

List<_RecordedDateOption> _recordedDateOptions(
  AppData data, {
  String? includeDay,
}) {
  final byDay = <String, List<Session>>{};
  final selected = includeDay == null ? null : calendarDate(includeDay);
  final selectedStart = selected?.millisecondsSinceEpoch;
  final selectedEnd = selected == null
      ? null
      : calendarOffset(selected, 1).millisecondsSinceEpoch;
  for (final session in data.sessions.where(WorkLedger.complete)) {
    final startLocal = DateTime.fromMillisecondsSinceEpoch(session.started);
    final endLocal = DateTime.fromMillisecondsSinceEpoch(session.ended!);
    final startDay = dayKey(startLocal);
    final endDay = dayKey(endLocal);
    final covered = {
      startDay,
      if (endLocal.isAfter(calendarDate(endDay))) endDay,
      if (selectedStart != null &&
          session.started < selectedEnd! &&
          session.ended! > selectedStart)
        includeDay!,
    };
    for (final day in covered) {
      (byDay[day] ??= []).add(session);
    }
  }
  final configured = data.workPolicy.overtimeDates.keys.toSet();
  final days = <String>{
    for (final day in byDay.keys)
      if (!configured.contains(day) || day == includeDay) day,
    ?includeDay,
  }.toList()..sort((a, b) => b.compareTo(a));
  return [
    for (final day in days)
      () {
        final list = byDay[day] ?? const <Session>[];
        final count = list.length;
        if (count == 0) {
          return _RecordedDateOption(
            day: day,
            count: 0,
            summary: 'No recorded sessions on this date',
          );
        }
        if (count == 1) {
          final s = list.first;
          return _RecordedDateOption(
            day: day,
            count: 1,
            summary:
                '1 session · ${clockTime(data, s.started)}–${clockTime(data, s.ended!)}',
          );
        }
        final totalMs = data.workLedger.byDay[day]?.gross ?? 0;
        return _RecordedDateOption(
          day: day,
          count: count,
          summary: totalMs > 0
              ? '$count sessions · ${_workDuration(totalMs)} worked'
              : '$count sessions recorded',
        );
      }(),
  ];
}

int _previewOvertimeForDate(AppData data, OvertimeDate candidate) =>
    data.previewOvertimeForDate(candidate);

class _OvertimePressScale extends StatefulWidget {
  const _OvertimePressScale({required this.builder});
  final Widget Function(ValueChanged<bool> onHighlightChanged) builder;

  @override
  State<_OvertimePressScale> createState() => _OvertimePressScaleState();
}

class _OvertimePressScaleState extends State<_OvertimePressScale> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) => AnimatedScale(
    scale: _pressed ? 0.98 : 1.0,
    duration: Motion.duration(context, 110),
    curve: Motion.curve,
    child: widget.builder(_setPressed),
  );
}

class _OvertimeChip extends StatelessWidget {
  const _OvertimeChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.enabled = true,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final IconData? icon;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tokens = Design.styleOf(context);
    final pillRadius = (tokens.controlRadius - 2).clamp(4.0, 20.0);
    final active = enabled && onTap != null;
    final bg = selected ? colors.primary : colors.surfaceContainerLow;
    final fg = selected
        ? colors.onPrimary
        : active
        ? colors.onSurface
        : colors.onSurfaceVariant.withValues(alpha: .55);
    return Semantics(
      button: true,
      selected: selected,
      enabled: active,
      child: _OvertimePressScale(
        builder: (onHighlightChanged) => Material(
          color: bg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(pillRadius),
            side: BorderSide(
              color: selected
                  ? colors.primary
                  : colors.outlineVariant.withValues(alpha: active ? 1.0 : .5),
              width: tokens.borderWidth,
            ),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(pillRadius),
            onHighlightChanged: active ? onHighlightChanged : null,
            onTap: active ? withFeedback(onTap) : null,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 34),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (icon != null) ...[
                      Icon(icon, size: 13, color: fg),
                      const SizedBox(width: 5),
                    ],
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: fg,
                          fontWeight: selected
                              ? FontWeight.w700
                              : FontWeight.w600,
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
    );
  }
}

class _OvertimeTabBar extends StatelessWidget {
  const _OvertimeTabBar({
    required this.active,
    required this.onChanged,
    required this.batchBadge,
  });

  final _OvertimeTab active;
  final ValueChanged<_OvertimeTab> onChanged;
  final int batchBadge;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final tokens = Design.styleOf(context);
    final innerRadius = (tokens.controlRadius - 3).clamp(4.0, 20.0);
    final duration = Motion.duration(context, 200);

    Widget tab(_OvertimeTab value, String label, {int badge = 0}) {
      final selected = active == value;
      return Expanded(
        child: Semantics(
          button: true,
          selected: selected,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: withFeedback(() => onChanged(value)),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 38),
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AnimatedDefaultTextStyle(
                          duration: duration,
                          curve: Motion.curve,
                          style:
                              (theme.textTheme.labelLarge ?? const TextStyle())
                                  .copyWith(
                                    fontSize: 13,
                                    fontWeight: selected
                                        ? FontWeight.w700
                                        : FontWeight.w600,
                                    color: selected
                                        ? colors.onSurface
                                        : colors.onSurfaceVariant,
                                  ),
                          child: Text(label, maxLines: 1),
                        ),
                        if (badge > 0) ...[
                          const SizedBox(width: 5),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: selected
                                  ? colors.primary.withValues(
                                      alpha: dark ? .18 : .12,
                                    )
                                  : colors.surfaceContainerHigh,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '$badge',
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontFamily: 'Geist Mono',
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                                fontSize: 10,
                                color: selected
                                    ? colors.primary
                                    : colors.onSurfaceVariant,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(tokens.controlRadius),
        border: Border.all(
          color: colors.outlineVariant,
          width: tokens.borderWidth,
        ),
      ),
      child: ElasticSegmentedTrack(
        count: 3,
        index: active.index,
        radius: innerRadius,
        color: colors.surface,
        borderColor: colors.outlineVariant.withValues(alpha: dark ? .95 : 1.0),
        borderWidth: tokens.borderWidth,
        child: Row(
          children: [
            tab(_OvertimeTab.dates, 'Dates'),
            tab(_OvertimeTab.batches, 'Batches', badge: batchBadge),
            tab(_OvertimeTab.policy, 'Policy'),
          ],
        ),
      ),
    );
  }
}

class _OvertimeScreen extends ConsumerStatefulWidget {
  const _OvertimeScreen(this.initial);
  final AppData initial;

  @override
  ConsumerState<_OvertimeScreen> createState() => _OvertimeScreenState();
}

class _OvertimeScreenState extends ConsumerState<_OvertimeScreen> {
  _OvertimeTab _tab = _OvertimeTab.dates;
  OvertimeStatus? _batchStatusFilter;

  late WorkEligibility _eligibility;
  late int _cutoff;
  late int _standard;
  late int _breakMinutes;
  late OvertimeBasis _basis;
  late int _rounding;
  late int _grace;
  late int _threshold;
  late Set<int> _overtimeWeekdays;
  late final TextEditingController _rateController;
  String? _rateCurrency;
  bool _policyDirty = false;
  bool _savingPolicy = false;
  bool _confirmingDiscard = false;
  bool _showMorePolicy = false;
  String? _syncedPolicyJson;
  AppData? _latestData;

  @override
  void initState() {
    super.initState();
    _rateController = TextEditingController();
    _applyPolicy(widget.initial.workPolicy, widget.initial.currency);
  }

  void _applyPolicy(WorkPolicy policy, String currency) {
    _eligibility = policy.eligibility;
    _cutoff = policy.cutoff;
    _standard = policy.standard;
    _breakMinutes = policy.breakMinutes;
    _basis = policy.basis;
    _rounding = policy.rounding;
    _grace = policy.grace;
    _threshold = policy.threshold;
    _overtimeWeekdays = {...policy.overtimeWeekdays};
    _rateCurrency = policy.hourlyRate > 0
        ? (policy.hourlyRateCurrency ?? currency)
        : currency;
    _rateController.text = policy.hourlyRate > 0
        ? editableMoney(policy.hourlyRate, _rateCurrency!)
        : '';
    _syncedPolicyJson = policy.encode();
    _policyDirty = false;
  }

  @override
  void dispose() {
    _rateController.dispose();
    super.dispose();
  }

  ({int? minor, String? error}) _parseRateInput(String raw, String currency) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return (minor: 0, error: null);
    try {
      final parsed = parseMoney(trimmed, currency);
      if (parsed < 0 || parsed > maxMoneyMinor) {
        return (minor: null, error: 'Enter a valid amount for $currency.');
      }
      return (minor: parsed, error: null);
    } catch (_) {
      return (minor: null, error: 'Enter a valid amount for $currency.');
    }
  }

  bool _hasPolicyChanges(AppData data) {
    final p = data.workPolicy;
    final effectiveRateCurrency =
        _rateCurrency ?? p.hourlyRateCurrency ?? data.currency;
    final rateCheck = _parseRateInput(
      _rateController.text,
      effectiveRateCurrency,
    );
    if (_eligibility != p.eligibility ||
        _cutoff != p.cutoff ||
        _standard != p.standard ||
        _breakMinutes != p.breakMinutes ||
        _basis != p.basis ||
        _rounding != p.rounding ||
        _grace != p.grace ||
        _threshold != p.threshold ||
        _overtimeWeekdays.length != p.overtimeWeekdays.length ||
        !_overtimeWeekdays.containsAll(p.overtimeWeekdays)) {
      return true;
    }
    if (rateCheck.error != null) return true;
    final minor = rateCheck.minor ?? 0;
    if (minor != p.hourlyRate) return true;
    if (minor > 0 &&
        effectiveRateCurrency != (p.hourlyRateCurrency ?? data.currency)) {
      return true;
    }
    return false;
  }

  void _markPolicyDirty(VoidCallback fn) {
    setState(() {
      fn();
      final data = _latestData;
      _policyDirty = data == null ? true : _hasPolicyChanges(data);
    });
  }

  Future<bool> _confirmDiscardPolicyChanges(AppData data) async {
    if (_confirmingDiscard) return false;
    _confirmingDiscard = true;
    try {
      final discard = await confirm(
        context,
        'Discard changes?',
        'Are you sure you want to discard your unsaved policy changes?',
        action: 'Discard',
      );
      if (discard && mounted) {
        setState(() => _applyPolicy(data.workPolicy, data.currency));
      }
      return discard;
    } finally {
      _confirmingDiscard = false;
    }
  }

  Future<void> _handleBack(AppData data) async {
    if (_hasPolicyChanges(data)) {
      final discard = await _confirmDiscardPolicyChanges(data);
      if (!discard || !mounted) return;
    }
    if (mounted) Navigator.pop(context);
  }

  Future<void> _handleTabChange(AppData data, _OvertimeTab next) async {
    if (_tab == next) return;
    if (_tab == _OvertimeTab.policy && _hasPolicyChanges(data)) {
      final discard = await _confirmDiscardPolicyChanges(data);
      if (!discard || !mounted) return;
    }
    setState(() => _tab = next);
  }

  Future<void> _setBatchStatus(
    AppData data,
    OvertimeBatch batch,
    OvertimeStatus status,
  ) async {
    final members = data.work.members(batch.id, data.sessions).toList()
      ..sort((a, b) {
        final byDay = a.day.compareTo(b.day);
        if (byDay != 0) return byDay;
        final byStart = a.started.compareTo(b.started);
        if (byStart != 0) return byStart;
        return a.id.compareTo(b.id);
      });
    final totals = data.batchLedger(batch).combined(members);
    final batchPolicy = WorkPolicy.decode(batch.policy);
    final rateCurrency = batchPolicy.hourlyRateCurrency ?? data.currency;
    final rawEstimated = batchPolicy.hourlyRate > 0
        ? batchPolicy.estimatedPay(totals.overtime)
        : 0;
    final estimated = rateCurrency == data.currency ? rawEstimated : 0;
    await guarded(context, () async {
      final prompt = await ref
          .read(databaseProvider)
          .setOvertimeBatchStatus(batch.id, status);
      if (!mounted) return;
      dataToast(context, 'Overtime batch', DataAction.updated);
      if (prompt) {
        await panel(
          context,
          EntryForm(
            data: data,
            day: dayKey(DateTime.now()),
            kind: 'income',
            overtimeBatchId: batch.id,
            overtimeTotal: totals.overtime,
            overtimeEstimatedAmount: estimated > 0 ? estimated : null,
          ),
        );
      }
    });
  }

  Future<void> _savePolicy(AppData data) async {
    if (_savingPolicy) return;
    setState(() => _savingPolicy = true);
    await guarded(context, () async {
      final rateCurrency =
          _rateCurrency ?? data.workPolicy.hourlyRateCurrency ?? data.currency;
      final rawRate = _rateController.text.trim();
      final rateMinor = rawRate.isEmpty ? 0 : parseMoney(rawRate, rateCurrency);
      final next = WorkPolicy(
        standard: _standard,
        cutoff: _cutoff,
        breakMinutes: _breakMinutes,
        eligibility: _eligibility,
        basis: _basis,
        grace: _grace,
        threshold: _threshold,
        rounding: _rounding,
        hourlyRate: rateMinor,
        hourlyRateCurrency: rateMinor > 0 ? rateCurrency : null,
        overtimeWeekdays: Set.unmodifiable(_overtimeWeekdays),
      );
      await ref.read(databaseProvider).saveWorkPolicy(next);
      if (!mounted) return;
      setState(() {
        _rateCurrency = rateMinor > 0 ? rateCurrency : data.currency;
        _syncedPolicyJson = next.encode(
          dates: data.workPolicy.overtimeDates,
          weekdays: next.overtimeWeekdays,
        );
        _policyDirty = false;
      });
      dataToast(context, 'Working hours policy', DataAction.updated);
    });
    if (mounted) setState(() => _savingPolicy = false);
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(dataProvider).value ?? widget.initial;
    _latestData = data;
    final policyJson = data.workPolicy.encode();
    if (!_policyDirty && policyJson != _syncedPolicyJson) {
      _applyPolicy(data.workPolicy, data.currency);
    }
    final effectiveRateCurrency =
        _rateCurrency ?? data.workPolicy.hourlyRateCurrency ?? data.currency;
    final rateCheck = _parseRateInput(
      _rateController.text,
      effectiveRateCurrency,
    );
    final hasPolicyChanges = _hasPolicyChanges(data);
    final otSessions =
        data.sessions
            .where(
              (s) =>
                  WorkLedger.complete(s) &&
                  (data.hoursFor(s.id)?.overtime ?? 0) > 0,
            )
            .toList()
          ..sort((a, b) {
            final byDay = b.day.compareTo(a.day);
            if (byDay != 0) return byDay;
            final byStart = b.started.compareTo(a.started);
            if (byStart != 0) return byStart;
            return b.id.compareTo(a.id);
          });
    final totalSessionOtMs = otSessions.fold<int>(
      0,
      (sum, s) => sum + (data.hoursFor(s.id)?.overtime ?? 0),
    );
    final unbatchedCompleted =
        data.sessions
            .where(
              (s) =>
                  WorkLedger.complete(s) &&
                  data.work.sessions[s.id]?.batchId == null,
            )
            .toList()
          ..sort((a, b) => b.started.compareTo(a.started));
    final unbatched = unbatchedCompleted
        .where((s) => (data.workLedger.bySession[s.id]?.overtime ?? 0) > 0)
        .toList();
    final unbatchedOtMs = data.workLedger.combined(unbatched).overtime;
    final allOtMs = totalSessionOtMs;
    final batches = data.work.batches;
    final savedRateCurrency =
        data.workPolicy.hourlyRateCurrency ?? data.currency;
    final (pillLabel, pillHighlight, pillSemantics) = switch (_tab) {
      _OvertimeTab.dates => (
        '${_workDuration(totalSessionOtMs)} OT',
        totalSessionOtMs > 0,
        '${_workDuration(totalSessionOtMs)} overtime',
      ),
      _OvertimeTab.batches =>
        unbatchedOtMs > 0
            ? (
                '${_workDuration(unbatchedOtMs)} ready',
                true,
                '${_workDuration(unbatchedOtMs)} overtime ready to batch',
              )
            : (
                '${batches.length} ${batches.length == 1 ? 'batch' : 'batches'}',
                false,
                '${batches.length} saved overtime batches',
              ),
      _OvertimeTab.policy =>
        data.workPolicy.hourlyRate > 0
            ? (
                '${money(data.workPolicy.hourlyRate, savedRateCurrency)}/hr',
                true,
                'Hourly overtime rate ${money(data.workPolicy.hourlyRate, savedRateCurrency)}',
              )
            : (
                '${_workDuration(allOtMs)} total OT',
                allOtMs > 0,
                '${_workDuration(allOtMs)} total overtime',
              ),
    };
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tokens = Design.styleOf(context);
    final pillRadius = (tokens.controlRadius - 2).clamp(4.0, 20.0);
    final topSafe = math.max(
      MediaQuery.paddingOf(context).top,
      MediaQuery.viewPaddingOf(context).top,
    );

    final bottomAction = switch (_tab) {
      _OvertimeTab.dates => AppButton(
        label: 'Add date',
        icon: LucideIcons.plus,
        onPressed: () => _openAddOvertimeDate(context, data),
      ),
      _OvertimeTab.batches => AppButton(
        label: 'Create a Batch',
        icon: LucideIcons.layers,
        onPressed: unbatchedCompleted.isEmpty
            ? null
            : () => _openCreateBatch(context, data),
      ),
      _OvertimeTab.policy => AppButton(
        label: 'Save policy',
        busy: _savingPolicy,
        onPressed: !_savingPolicy && hasPolicyChanges && rateCheck.error == null
            ? () => _savePolicy(data)
            : null,
      ),
    };

    return PopScope(
      canPop: !hasPolicyChanges,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && hasPolicyChanges) _handleBack(data);
      },
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        body: Stack(
          children: [
            const Positioned.fill(child: CanvasBackground()),
            SafeArea(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                    child: Row(
                      children: [
                        GlassCircleButton(
                          tooltip: 'Back to Sessions',
                          icon: LucideIcons.arrowLeft,
                          onPressed: withFeedback(() => _handleBack(data))!,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Semantics(
                                header: true,
                                child: Text(
                                  'Overtime',
                                  style: theme.textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.5,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerRight,
                            child: AnimatedContainer(
                              duration: Motion.duration(context, 180),
                              curve: Motion.curve,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: pillHighlight
                                    ? tokens.positiveColor.withValues(
                                        alpha:
                                            theme.brightness == Brightness.dark
                                            ? .16
                                            : .10,
                                      )
                                    : colors.surfaceContainerLow,
                                borderRadius: BorderRadius.circular(pillRadius),
                                border: Border.all(
                                  color: pillHighlight
                                      ? tokens.positiveColor.withValues(
                                          alpha:
                                              theme.brightness ==
                                                  Brightness.dark
                                              ? .42
                                              : .30,
                                        )
                                      : colors.outlineVariant,
                                  width: tokens.borderWidth,
                                ),
                              ),
                              child: AnimatedSwitcher(
                                duration: Motion.duration(context, 160),
                                switchInCurve: Motion.curve,
                                switchOutCurve: Motion.curve,
                                child: Text(
                                  pillLabel,
                                  key: ValueKey(pillLabel),
                                  semanticsLabel: pillSemantics,
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    fontFamily: 'Geist Mono',
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                    color: pillHighlight
                                        ? tokens.positiveColor
                                        : colors.onSurfaceVariant,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: _OvertimeTabBar(
                      active: _tab,
                      batchBadge: unbatched.length,
                      onChanged: (next) => _handleTabChange(data, next),
                    ),
                  ),
                  Divider(
                    height: 1,
                    thickness: tokens.borderWidth,
                    color: colors.outlineVariant.withValues(alpha: .75),
                  ),
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: Motion.duration(context, 180),
                      switchInCurve: Motion.curve,
                      switchOutCurve: Motion.curve,
                      layoutBuilder: (current, _) =>
                          current ?? const SizedBox.shrink(),
                      child: switch (_tab) {
                        _OvertimeTab.dates => _OvertimeDatesTab(
                          key: const ValueKey('dates'),
                          data: data,
                          sessions: otSessions,
                          unbatchedCount: unbatched.length,
                          onOpenBatches: () =>
                              _handleTabChange(data, _OvertimeTab.batches),
                          onOpenPolicy: () =>
                              _handleTabChange(data, _OvertimeTab.policy),
                        ),
                        _OvertimeTab.batches => _OvertimeBatchesTab(
                          key: const ValueKey('batches'),
                          data: data,
                          unbatched: unbatched,
                          unbatchedOtMs: unbatchedOtMs,
                          hasAnyCompletedUnbatched:
                              unbatchedCompleted.isNotEmpty,
                          statusFilter: _batchStatusFilter,
                          onStatusFilterChanged: (next) =>
                              setState(() => _batchStatusFilter = next),
                          onCreateBatch: () => _openCreateBatch(context, data),
                          onOpenDates: () =>
                              _handleTabChange(data, _OvertimeTab.dates),
                          onOpenPolicy: () =>
                              _handleTabChange(data, _OvertimeTab.policy),
                          onStatusChanged: (batch, status) =>
                              _setBatchStatus(data, batch, status),
                        ),
                        _OvertimeTab.policy => _OvertimePolicyTab(
                          key: const ValueKey('policy'),
                          data: data,
                          rateCurrency: effectiveRateCurrency,
                          rateError: rateCheck.error,
                          eligibility: _eligibility,
                          cutoff: _cutoff,
                          standard: _standard,
                          breakMinutes: _breakMinutes,
                          basis: _basis,
                          rounding: _rounding,
                          grace: _grace,
                          threshold: _threshold,
                          overtimeWeekdays: _overtimeWeekdays,
                          rateController: _rateController,
                          showMore: _showMorePolicy,
                          onToggleMore: () => setState(
                            () => _showMorePolicy = !_showMorePolicy,
                          ),
                          onToggleWeekday: (weekday) => _markPolicyDirty(() {
                            if (!_overtimeWeekdays.remove(weekday)) {
                              _overtimeWeekdays.add(weekday);
                            }
                          }),
                          onRateChanged: () => _markPolicyDirty(() {
                            if (_rateController.text.trim().isEmpty) {
                              _rateCurrency = data.currency;
                            }
                          }),
                          onClearRate: () => _markPolicyDirty(() {
                            _rateController.clear();
                            _rateCurrency = data.currency;
                          }),
                          onEligibilityChanged: (v) =>
                              _markPolicyDirty(() => _eligibility = v),
                          onCutoffChanged: (v) =>
                              _markPolicyDirty(() => _cutoff = v),
                          onStandardChanged: (v) => _markPolicyDirty(
                            () => _standard = v.clamp(60, 1440),
                          ),
                          onBreakChanged: (v) => _markPolicyDirty(
                            () => _breakMinutes = v.clamp(0, 1440),
                          ),
                          onBasisChanged: (v) =>
                              _markPolicyDirty(() => _basis = v),
                          onRoundingChanged: (v) =>
                              _markPolicyDirty(() => _rounding = v),
                          onGraceChanged: (v) =>
                              _markPolicyDirty(() => _grace = v.clamp(0, 1440)),
                          onThresholdChanged: (v) => _markPolicyDirty(
                            () => _threshold = v.clamp(0, 1440),
                          ),
                        ),
                      },
                    ),
                  ),
                  AnimatedSwitcher(
                    duration: Motion.duration(context, 160),
                    switchInCurve: Motion.curve,
                    switchOutCurve: Motion.curve,
                    layoutBuilder: (current, _) =>
                        current ?? const SizedBox.shrink(),
                    child: Container(
                      key: ValueKey(_tab),
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: colors.surface,
                        border: Border(
                          top: BorderSide(
                            color: colors.outlineVariant,
                            width: tokens.borderWidth,
                          ),
                        ),
                      ),
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                      child: bottomAction,
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              top: topSafe + 8,
              left: 16,
              right: 16,
              child: IgnorePointer(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: AnimatedSwitcher(
                    duration: Motion.duration(context, 180),
                    switchInCurve: Motion.curve,
                    switchOutCurve: Motion.curve,
                    transitionBuilder: (child, anim) => FadeTransition(
                      opacity: anim,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: const Offset(0, -0.35),
                          end: Offset.zero,
                        ).animate(anim),
                        child: child,
                      ),
                    ),
                    child: hasPolicyChanges
                        ? Surface(
                            key: const ValueKey(
                              'overtime-policy-unsaved-toast',
                            ),
                            floating: true,
                            borderRadius: BorderRadius.circular(
                              tokens.controlRadius + 4,
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 7,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  LucideIcons.circleAlert,
                                  size: 16,
                                  color: colors.primary,
                                ),
                                const SizedBox(width: 6),
                                const Flexible(
                                  child: Text(
                                    'Changes not saved',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          )
                        : const SizedBox.shrink(
                            key: ValueKey('overtime-policy-unsaved-empty'),
                          ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OvertimeDatesTab extends StatelessWidget {
  const _OvertimeDatesTab({
    super.key,
    required this.data,
    required this.sessions,
    required this.unbatchedCount,
    required this.onOpenBatches,
    required this.onOpenPolicy,
  });

  final AppData data;
  final List<Session> sessions;
  final int unbatchedCount;
  final VoidCallback onOpenBatches;
  final VoidCallback onOpenPolicy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final tokens = Design.styleOf(context);
    final chipRadius = (tokens.controlRadius - 4).clamp(4.0, 16.0);
    final countLabel = sessions.isEmpty
        ? 'No overtime sessions'
        : sessions.length == 1
        ? '1 session'
        : '${sessions.length} sessions';
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  countLabel,
                  style: TextStyle(
                    fontFamily: 'Geist Mono',
                    fontFeatures: const [FontFeature.tabularFigures()],
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
              if (unbatchedCount > 0)
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Material(
                      color: colors.primary.withValues(alpha: dark ? .14 : .09),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(chipRadius),
                        side: BorderSide(
                          color: colors.primary.withValues(
                            alpha: dark ? .36 : .26,
                          ),
                          width: tokens.borderWidth,
                        ),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(chipRadius),
                        onTap: withFeedback(onOpenBatches),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 5,
                          ),
                          child: Text(
                            '$unbatchedCount ready to batch',
                            maxLines: 1,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: colors.primary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: sessions.isEmpty
              ? Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: colors.surface,
                        borderRadius: BorderRadius.circular(tokens.cardRadius),
                        border: Border.all(
                          color: colors.outlineVariant,
                          width: tokens.borderWidth,
                        ),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: colors.surfaceContainerLow,
                              borderRadius: BorderRadius.circular(
                                tokens.controlRadius,
                              ),
                              border: Border.all(
                                color: colors.outlineVariant,
                                width: tokens.borderWidth,
                              ),
                            ),
                            child: Icon(
                              LucideIcons.calendarClock,
                              size: 22,
                              color: colors.primary,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            'Sessions with overtime appear here. Add a date rule or adjust your policy to count overtime.',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 12),
                          _OvertimeChip(
                            label: 'Configure policy',
                            icon: LucideIcons.slidersHorizontal,
                            selected: false,
                            onTap: onOpenPolicy,
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(0, 4, 0, 20),
                  itemCount: sessions.length,
                  separatorBuilder: (_, _) => Divider(
                    height: 1,
                    thickness: tokens.borderWidth,
                    indent: 16,
                    endIndent: 16,
                    color: colors.outlineVariant.withValues(
                      alpha: dark ? .70 : .80,
                    ),
                  ),
                  itemBuilder: (context, index) => _OvertimeSessionDateRow(
                    key: ValueKey(sessions[index].id),
                    data: data,
                    session: sessions[index],
                  ),
                ),
        ),
      ],
    );
  }
}

class _OvertimeSessionDateRow extends StatelessWidget {
  const _OvertimeSessionDateRow({
    super.key,
    required this.data,
    required this.session,
  });

  final AppData data;
  final Session session;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final tokens = Design.styleOf(context);
    final chipRadius = (tokens.controlRadius - 4).clamp(4.0, 16.0);
    final otMs = data.hoursFor(session.id)?.overtime ?? 0;
    final earned = _workDuration(otMs);
    final rule = data.workPolicy.overtimeDates[session.day];
    final dayDate = calendarDate(session.day);
    final isWeekdayAllDay =
        rule == null &&
        data.workPolicy.overtimeWeekdays.contains(dayDate.weekday);
    final batchId = data.work.sessions[session.id]?.batchId;
    final batch = batchId == null ? null : data.batchesById[batchId];
    final hasEditableOnDay = data.sessions.any((other) {
      if (other.day != session.day || !WorkLedger.complete(other)) return false;
      final otherBatchId = data.work.sessions[other.id]?.batchId;
      if (otherBatchId == null) return true;
      return data.batchesById[otherBatchId]?.paymentRecorded != true;
    });
    final lockedPaid = batch?.paymentRecorded == true && !hasEditableOnDay;
    final (batchLabel, batchColor) = batch?.paymentRecorded == true
        ? ('Paid', tokens.positiveColor)
        : batch != null
        ? ('Batched', colors.primary)
        : ('Unbatched', colors.onSurfaceVariant);
    final ruleBadge = rule == null
        ? (isWeekdayAllDay
              ? 'All-day (${DateFormat('EEE').format(dayDate)})'
              : null)
        : rule.allDay
        ? 'All-day OT'
        : rule.endMinute == 1440
        ? 'Cutoff ${_overtimeTimeLabel(data, rule.startMinute!)}'
        : 'OT window';
    final ruleDesc = rule == null
        ? (isWeekdayAllDay
              ? 'Weekly all-day OT'
              : 'Policy cutoff ${_overtimeTimeLabel(data, data.workPolicy.cutoff)}')
        : rule.allDay
        ? 'All day'
        : rule.endMinute == 1440
        ? 'After ${_overtimeTimeLabel(data, rule.startMinute!)} cutoff'
        : '${_overtimeTimeLabel(data, rule.startMinute!)}–${_overtimeTimeLabel(data, rule.endMinute!)} window';
    final note = session.note.trim();

    Widget badgeChip(String label, Color color) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
      decoration: BoxDecoration(
        color: color == colors.onSurfaceVariant
            ? colors.surfaceContainerLow
            : color.withValues(alpha: dark ? .16 : .10),
        borderRadius: BorderRadius.circular(chipRadius),
        border: Border.all(
          color: color == colors.onSurfaceVariant
              ? colors.outlineVariant
              : color.withValues(alpha: dark ? .40 : .28),
          width: tokens.borderWidth,
        ),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: withFeedback(() {
          if (lockedPaid) {
            toast(
              context,
              'Paid overtime batches are locked.',
              icon: LucideIcons.lock,
            );
            return;
          }
          panel(
            context,
            _OvertimeDateSheet.forDay(
              data,
              date: rule,
              initialDay: session.day,
              defaultToCutoff: rule == null,
            ),
          );
        }),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 3,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          _overtimeDayLabel(session.day),
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            letterSpacing: -.2,
                          ),
                        ),
                        badgeChip(batchLabel, batchColor),
                        if (ruleBadge != null)
                          badgeChip(ruleBadge, colors.primary),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${session.kind} · ${clockTime(data, session.started)}–${clockTime(data, session.ended!)} · $ruleDesc',
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    if (note.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Icon(
                            LucideIcons.stickyNote,
                            size: 11.5,
                            color: colors.onSurfaceVariant.withValues(
                              alpha: .8,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              note,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontSize: 11.5,
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 10),
              AnimatedSwitcher(
                duration: Motion.duration(context, 160),
                switchInCurve: Motion.curve,
                switchOutCurve: Motion.curve,
                child: Row(
                  key: ValueKey(earned),
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '$earned OT',
                      semanticsLabel: '$earned overtime earned',
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontFamily: 'Geist Mono',
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: tokens.positiveColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Icon(
                      rule?.allDay == true
                          ? LucideIcons.calendarDays
                          : LucideIcons.clock,
                      size: 13,
                      color: tokens.positiveColor,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                LucideIcons.chevronRight,
                size: 15,
                color: colors.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OvertimeBatchesTab extends StatelessWidget {
  const _OvertimeBatchesTab({
    super.key,
    required this.data,
    required this.unbatched,
    required this.unbatchedOtMs,
    required this.hasAnyCompletedUnbatched,
    required this.statusFilter,
    required this.onStatusFilterChanged,
    required this.onCreateBatch,
    required this.onOpenDates,
    required this.onOpenPolicy,
    required this.onStatusChanged,
  });

  final AppData data;
  final List<Session> unbatched;
  final int unbatchedOtMs;
  final bool hasAnyCompletedUnbatched;
  final OvertimeStatus? statusFilter;
  final ValueChanged<OvertimeStatus?> onStatusFilterChanged;
  final VoidCallback onCreateBatch;
  final VoidCallback onOpenDates;
  final VoidCallback onOpenPolicy;
  final void Function(OvertimeBatch batch, OvertimeStatus status)
  onStatusChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final tokens = Design.styleOf(context);
    final batches = data.work.batches;
    final hasAny = unbatched.isNotEmpty || batches.isNotEmpty;
    if (!hasAny) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(tokens.cardRadius),
              border: Border.all(
                color: colors.outlineVariant,
                width: tokens.borderWidth,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(tokens.controlRadius),
                    border: Border.all(
                      color: colors.outlineVariant,
                      width: tokens.borderWidth,
                    ),
                  ),
                  child: Icon(
                    LucideIcons.layers,
                    size: 22,
                    color: colors.primary,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  hasAnyCompletedUnbatched
                      ? 'No overtime sessions yet. Open Create a Batch to include 0m OT sessions and mark all-day OT.'
                      : 'Completed overtime sessions appear here so you can group them into a batch and record Finance income.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    _OvertimeChip(
                      label: 'Add overtime date',
                      icon: LucideIcons.calendarPlus,
                      selected: false,
                      onTap: onOpenDates,
                    ),
                    _OvertimeChip(
                      label: 'Configure policy',
                      icon: LucideIcons.slidersHorizontal,
                      selected: false,
                      onTap: onOpenPolicy,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    }

    final sectionStyle = TextStyle(
      fontFamily: 'Geist Mono',
      fontSize: 10,
      letterSpacing: 1.5,
      fontWeight: FontWeight.w600,
      color: colors.onSurfaceVariant,
    );
    final policy = data.workPolicy;
    final rateCurrency = policy.hourlyRateCurrency ?? data.currency;
    final readyEstPay = policy.hourlyRate > 0
        ? policy.estimatedPay(unbatchedOtMs)
        : 0;
    final filteredBatches = statusFilter == null
        ? batches
        : batches.where((b) => b.status == statusFilter!.name).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      children: [
        if (unbatched.isNotEmpty) ...[
          Material(
            color: colors.primary.withValues(alpha: dark ? .12 : .07),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(tokens.cardRadius),
              side: BorderSide(
                color: colors.primary.withValues(alpha: dark ? .42 : .30),
                width: tokens.borderWidth,
              ),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(tokens.cardRadius),
              onTap: withFeedback(onCreateBatch),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    Icon(LucideIcons.layers, size: 18, color: colors.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${unbatched.length} ${unbatched.length == 1 ? 'session' : 'sessions'} · ${_workDuration(unbatchedOtMs)} ready to batch',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                              color: colors.onSurface,
                            ),
                          ),
                          if (readyEstPay > 0) ...[
                            const SizedBox(height: 2),
                            Text(
                              'Est. ${money(readyEstPay, rateCurrency)} at ${money(policy.hourlyRate, rateCurrency)}/hr',
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontFamily: 'Geist Mono',
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Create',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: colors.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Icon(
                      LucideIcons.chevronRight,
                      size: 15,
                      color: colors.primary,
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (batches.isNotEmpty) const SizedBox(height: 16),
        ],
        if (batches.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 8, left: 2),
            child: Row(
              children: [
                Expanded(child: Text('SAVED BATCHES', style: sectionStyle)),
                Text(
                  statusFilter == null
                      ? '${batches.length}'
                      : '${filteredBatches.length} of ${batches.length}',
                  style: sectionStyle.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          if (batches.length >= 2) ...[
            ElasticMeasuredTabs(
              labels: const [
                'All',
                'Pending',
                'Submitted',
                'Filed',
                'Received',
              ],
              index: statusFilter == null ? 0 : statusFilter!.index + 1,
              onChanged: (idx) => onStatusFilterChanged(
                idx == 0 ? null : OvertimeStatus.values[idx - 1],
              ),
            ),
            const SizedBox(height: 10),
          ],
          if (filteredBatches.isEmpty)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(tokens.cardRadius),
                border: Border.all(
                  color: colors.outlineVariant,
                  width: tokens.borderWidth,
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'No ${statusFilter!.label.toLowerCase()} batches',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  _OvertimeChip(
                    label: 'Show all',
                    selected: false,
                    onTap: () => onStatusFilterChanged(null),
                  ),
                ],
              ),
            )
          else
            for (final batch in filteredBatches) ...[
              _OvertimeBatchCard(
                data: data,
                batch: batch,
                onStatusChanged: (status) => onStatusChanged(batch, status),
              ),
              const SizedBox(height: 10),
            ],
        ],
      ],
    );
  }
}

class _OvertimeBatchCard extends StatelessWidget {
  const _OvertimeBatchCard({
    required this.data,
    required this.batch,
    required this.onStatusChanged,
  });
  final AppData data;
  final OvertimeBatch batch;
  final ValueChanged<OvertimeStatus> onStatusChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final tokens = Design.styleOf(context);
    final chipRadius = (tokens.controlRadius - 4).clamp(4.0, 16.0);
    final iconRadius = (tokens.controlRadius - 3).clamp(4.0, 16.0);
    final members = data.work.members(batch.id, data.sessions).toList()
      ..sort((a, b) {
        final byDay = a.day.compareTo(b.day);
        if (byDay != 0) return byDay;
        final byStart = a.started.compareTo(b.started);
        if (byStart != 0) return byStart;
        return a.id.compareTo(b.id);
      });
    final ledger = data.batchLedger(batch);
    final totals = ledger.combined(members);
    final batchPolicy = WorkPolicy.decode(batch.policy);
    final rateCurrency = batchPolicy.hourlyRateCurrency ?? data.currency;
    final rawEstimated = batchPolicy.hourlyRate > 0
        ? batchPolicy.estimatedPay(totals.overtime)
        : 0;
    final estimated = rateCurrency == data.currency ? rawEstimated : 0;
    final status = OvertimeStatus.values.byName(batch.status);
    final palette = _batchPalette(context, status, batch.paymentRecorded);
    final payment = data.entries
        .where((e) => e.occurrence == WorkHoursBook.paymentKey(batch.id))
        .firstOrNull;
    final countText =
        '(${members.length} ${members.length == 1 ? 'session' : 'sessions'})';

    return _OvertimePressScale(
      builder: (onHighlightChanged) => InkWell(
        borderRadius: BorderRadius.circular(tokens.cardRadius),
        onHighlightChanged: onHighlightChanged,
        onTap: withFeedback(
          () => panel(context, _OvertimeBatchSheet(data, batch.id)),
        ),
        child: AnimatedContainer(
          duration: Motion.duration(context, 220),
          curve: Motion.curve,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: palette.background,
            borderRadius: BorderRadius.circular(tokens.cardRadius),
            border: Border.all(
              color: palette.border,
              width: tokens.borderWidth,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 7,
                      runSpacing: 4,
                      children: [
                        Text(
                          data.batchName(batch.id),
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -.2,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: colors.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(chipRadius),
                            border: Border.all(
                              color: colors.outlineVariant,
                              width: tokens.borderWidth,
                            ),
                          ),
                          child: Text(
                            countText,
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontFamily: 'Geist Mono',
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Material(
                    color: colors.surfaceContainerLow,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(iconRadius),
                      side: BorderSide(
                        color: colors.outlineVariant,
                        width: tokens.borderWidth,
                      ),
                    ),
                    child: IconButton(
                      tooltip: 'Rename batch',
                      style: IconButton.styleFrom(
                        minimumSize: const Size(32, 32),
                        padding: EdgeInsets.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: withFeedback(
                        () => panel(context, _RenameBatchSheet(data, batch.id)),
                      ),
                      icon: Icon(
                        LucideIcons.pencil,
                        size: 13.5,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Builder(
                    builder: (anchor) => Semantics(
                      button: !batch.paymentRecorded,
                      label: batch.paymentRecorded
                          ? 'Batch status: ${palette.label}'
                          : 'Change batch status, currently ${palette.label}',
                      child: Material(
                        color: palette.accent.withValues(
                          alpha: dark ? .16 : .11,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(999),
                          side: BorderSide(
                            color: palette.accent.withValues(
                              alpha: dark ? .40 : .28,
                            ),
                            width: tokens.borderWidth,
                          ),
                        ),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(999),
                          onTap: batch.paymentRecorded
                              ? null
                              : withFeedback(() async {
                                  final next =
                                      await showChoiceMenu<OvertimeStatus>(
                                        anchor,
                                        choices: {
                                          for (final option
                                              in OvertimeStatus.values)
                                            option: option.label,
                                        },
                                        selected: status,
                                      );
                                  if (next != null && next != status) {
                                    onStatusChanged(next);
                                  }
                                }),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  palette.icon,
                                  size: 12,
                                  color: palette.accent,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  palette.label,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: palette.accent,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                if (!batch.paymentRecorded) ...[
                                  const SizedBox(width: 3),
                                  Icon(
                                    LucideIcons.chevronDown,
                                    size: 11,
                                    color: palette.accent,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (!batch.paymentRecorded && batchPolicy.hourlyRate > 0)
                    Text(
                      '${money(batchPolicy.hourlyRate, rateCurrency)}/hr',
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontFamily: 'Geist Mono',
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              _BatchSessionsTable(
                data: data,
                members: members,
                ledger: ledger,
                totalOvertimeMs: totals.overtime,
                estimatedPay: !batch.paymentRecorded ? estimated : 0,
                currency: data.currency,
                maxRows: 4,
                accent: palette.accent,
              ),
              if (batch.paymentRecorded) ...[
                const SizedBox(height: 10),
                _BatchReceiptCard(
                  data: data,
                  payment: payment,
                  palette: palette,
                  compact: true,
                ),
              ] else if (rawEstimated > 0 && estimated == 0) ...[
                const SizedBox(height: 6),
                Text(
                  'Est. ${money(rawEstimated, rateCurrency)}',
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontFamily: 'Geist Mono',
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

const _overtimeWeekdayOptions = <(int, String)>[
  (DateTime.sunday, 'Sun'),
  (DateTime.monday, 'Mon'),
  (DateTime.tuesday, 'Tue'),
  (DateTime.wednesday, 'Wed'),
  (DateTime.thursday, 'Thu'),
  (DateTime.friday, 'Fri'),
  (DateTime.saturday, 'Sat'),
];

String _weekdaySummary(Set<int> weekdays) {
  if (weekdays.isEmpty) return 'None';
  return [
    for (final entry in _overtimeWeekdayOptions)
      if (weekdays.contains(entry.$1)) entry.$2,
  ].join(', ');
}

class _OvertimePolicyTab extends StatelessWidget {
  const _OvertimePolicyTab({
    super.key,
    required this.data,
    required this.rateCurrency,
    required this.rateError,
    required this.eligibility,
    required this.cutoff,
    required this.standard,
    required this.breakMinutes,
    required this.basis,
    required this.rounding,
    required this.grace,
    required this.threshold,
    required this.overtimeWeekdays,
    required this.rateController,
    required this.showMore,
    required this.onToggleMore,
    required this.onToggleWeekday,
    required this.onRateChanged,
    required this.onClearRate,
    required this.onEligibilityChanged,
    required this.onCutoffChanged,
    required this.onStandardChanged,
    required this.onBreakChanged,
    required this.onBasisChanged,
    required this.onRoundingChanged,
    required this.onGraceChanged,
    required this.onThresholdChanged,
  });

  final AppData data;
  final String rateCurrency;
  final String? rateError;
  final WorkEligibility eligibility;
  final int cutoff, standard, breakMinutes, rounding, grace, threshold;
  final Set<int> overtimeWeekdays;
  final OvertimeBasis basis;
  final TextEditingController rateController;
  final bool showMore;
  final VoidCallback onToggleMore, onRateChanged, onClearRate;
  final ValueChanged<int> onToggleWeekday;
  final ValueChanged<WorkEligibility> onEligibilityChanged;
  final ValueChanged<int> onCutoffChanged,
      onStandardChanged,
      onBreakChanged,
      onRoundingChanged,
      onGraceChanged,
      onThresholdChanged;
  final ValueChanged<OvertimeBasis> onBasisChanged;

  Widget _sectionLabel(BuildContext context, String text, {String? value}) {
    final colors = Theme.of(context).colorScheme;
    return Row(
      children: [
        Expanded(
          child: Text(
            text.toUpperCase(),
            style: TextStyle(
              fontFamily: 'Geist Mono',
              fontSize: 10,
              letterSpacing: 1.4,
              fontWeight: FontWeight.w600,
              color: colors.onSurfaceVariant,
            ),
          ),
        ),
        if (value != null)
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(
                value,
                maxLines: 1,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  fontFamily: 'Geist Mono',
                  fontFeatures: const [FontFeature.tabularFigures()],
                  fontWeight: FontWeight.w700,
                  color: colors.onSurface,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _policyCard(BuildContext context, {required List<Widget> children}) {
    final colors = Theme.of(context).colorScheme;
    final tokens = Design.styleOf(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(tokens.cardRadius),
        border: Border.all(
          color: colors.outlineVariant,
          width: tokens.borderWidth,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }

  Widget _stepper(
    BuildContext context, {
    required String minusLabel,
    required String plusLabel,
    required VoidCallback? onMinus,
    required VoidCallback? onPlus,
  }) => Row(
    children: [
      Expanded(
        child: _OvertimeChip(
          label: minusLabel,
          selected: false,
          onTap: onMinus,
        ),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: _OvertimeChip(label: plusLabel, selected: false, onTap: onPlus),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tokens = Design.styleOf(context);
    final pillRadius = (tokens.controlRadius - 2).clamp(4.0, 20.0);
    int? parsedRate;
    final rawRate = rateController.text.trim();
    if (rawRate.isNotEmpty && rateError == null) {
      try {
        parsedRate = parseMoney(rawRate, rateCurrency);
      } catch (_) {}
    }
    final isOff = eligibility == WorkEligibility.off;
    final cutoffUnused = isOff || basis == OvertimeBasis.daily;
    final standardUnused = isOff || basis == OvertimeBasis.cutoff;

    Widget dimmedCard({required bool dimmed, required Widget child}) =>
        AnimatedOpacity(
          duration: Motion.duration(context, 160),
          opacity: dimmed ? 0.48 : 1.0,
          child: child,
        );

    return KeyboardFocusRevealer(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _policyCard(
              context,
              children: [
                _sectionLabel(
                  context,
                  'Pay per hour',
                  value: parsedRate != null && parsedRate > 0
                      ? '${money(parsedRate, rateCurrency)}/hr'
                      : 'Not set',
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: rateController,
                  onChanged: (_) => onRateChanged(),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  style: const TextStyle(
                    fontFamily: 'Geist Mono',
                    fontFeatures: [FontFeature.tabularFigures()],
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Hourly rate · $rateCurrency',
                    hintText: 'e.g. 150.00',
                    errorText: rateError,
                    isDense: true,
                    suffixIcon: rawRate.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear rate',
                            onPressed: withFeedback(onClearRate),
                            icon: const Icon(LucideIcons.x, size: 16),
                          ),
                  ),
                ),
                if (parsedRate != null && parsedRate > 0) ...[
                  const SizedBox(height: 6),
                  Text(
                    rateCurrency == data.currency
                        ? '1h OT = ${money(parsedRate, rateCurrency)} (prefills income when batch is marked Received)'
                        : '1h OT = ${money(parsedRate, rateCurrency)} (saved in $rateCurrency; income prefill applies when currency matches)',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: tokens.positiveColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 10),
            _policyCard(
              context,
              children: [
                _sectionLabel(context, 'Eligible sessions'),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final entry in const [
                      (WorkEligibility.workAndOjt, 'Work & OJT'),
                      (WorkEligibility.workOnly, 'Work only'),
                      (WorkEligibility.all, 'All types'),
                      (WorkEligibility.off, 'Off'),
                    ])
                      _OvertimeChip(
                        label: entry.$2,
                        selected: eligibility == entry.$1,
                        onTap: () => onEligibilityChanged(entry.$1),
                      ),
                  ],
                ),
                if (isOff) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Overtime calculation is off',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 10),
            dimmedCard(
              dimmed: cutoffUnused,
              child: _policyCard(
                context,
                children: [
                  _sectionLabel(
                    context,
                    'Regular cutoff',
                    value: _overtimeTimeLabel(data, cutoff),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final minute in const [960, 1020, 1080])
                        _OvertimeChip(
                          label: _overtimeTimeLabel(data, minute),
                          selected: cutoff == minute,
                          onTap: () => onCutoffChanged(minute),
                        ),
                      _OvertimeChip(
                        label: 'Custom…',
                        icon: LucideIcons.clock,
                        selected: !const [960, 1020, 1080].contains(cutoff),
                        onTap: () async {
                          final chosen = await showWheelTimePicker(
                            context: context,
                            initialTime: TimeOfDay(
                              hour: cutoff ~/ 60,
                              minute: cutoff % 60,
                            ),
                          );
                          if (chosen != null) {
                            onCutoffChanged(chosen.hour * 60 + chosen.minute);
                          }
                        },
                      ),
                    ],
                  ),
                  if (!isOff && basis == OvertimeBasis.daily) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Not used in Over daily hours mode',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 10),
            dimmedCard(
              dimmed: standardUnused,
              child: _policyCard(
                context,
                children: [
                  _sectionLabel(
                    context,
                    'Daily standard',
                    value: _workDuration(
                      standard * Duration.millisecondsPerMinute,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final hours in const [6, 7, 8, 9])
                        _OvertimeChip(
                          label: '${hours}h',
                          selected: standard == hours * 60,
                          onTap: () => onStandardChanged(hours * 60),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  _stepper(
                    context,
                    minusLabel: '−30m',
                    plusLabel: '+30m',
                    onMinus: standard > 60
                        ? () => onStandardChanged(standard - 30)
                        : null,
                    onPlus: standard < 1440
                        ? () => onStandardChanged(standard + 30)
                        : null,
                  ),
                  if (!isOff && basis == OvertimeBasis.cutoff) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Not used in After cutoff mode',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 10),
            dimmedCard(
              dimmed: isOff,
              child: _policyCard(
                context,
                children: [
                  _sectionLabel(
                    context,
                    'Default break',
                    value: breakMinutes == 0
                        ? 'None'
                        : _workDuration(
                            breakMinutes * Duration.millisecondsPerMinute,
                          ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final item in const [
                        (0, 'None'),
                        (30, '30m'),
                        (60, '1h'),
                        (90, '1h 30m'),
                      ])
                        _OvertimeChip(
                          label: item.$2,
                          selected: breakMinutes == item.$1,
                          onTap: () => onBreakChanged(item.$1),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  _stepper(
                    context,
                    minusLabel: '−15m',
                    plusLabel: '+15m',
                    onMinus: breakMinutes > 0
                        ? () => onBreakChanged(breakMinutes - 15)
                        : null,
                    onPlus: breakMinutes < 1440
                        ? () => onBreakChanged(breakMinutes + 15)
                        : null,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            dimmedCard(
              dimmed: isOff,
              child: _policyCard(
                context,
                children: [
                  InkWell(
                    borderRadius: BorderRadius.circular(pillRadius),
                    onTap: withFeedback(onToggleMore),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              showMore ? 'Hide more rules' : 'More rules',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: colors.primary,
                              ),
                            ),
                          ),
                          Icon(
                            showMore
                                ? LucideIcons.chevronUp
                                : LucideIcons.chevronDown,
                            size: 16,
                            color: colors.primary,
                          ),
                        ],
                      ),
                    ),
                  ),
                  AnimatedSwitcher(
                    duration: Motion.duration(context, 180),
                    switchInCurve: Motion.curve,
                    switchOutCurve: Motion.curve,
                    child: !showMore
                        ? const SizedBox.shrink(key: ValueKey('collapsed'))
                        : Column(
                            key: const ValueKey('expanded'),
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                ),
                                child: Divider(
                                  height: 1,
                                  thickness: tokens.borderWidth,
                                  color: colors.outlineVariant,
                                ),
                              ),
                              _sectionLabel(
                                context,
                                'All-day overtime days',
                                value: _weekdaySummary(overtimeWeekdays),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Selected weekdays count as whole-day overtime unless a specific date rule overrides it.',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  for (final entry in _overtimeWeekdayOptions)
                                    _OvertimeChip(
                                      label: entry.$2,
                                      selected: overtimeWeekdays.contains(
                                        entry.$1,
                                      ),
                                      onTap: () => onToggleWeekday(entry.$1),
                                    ),
                                ],
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                child: Divider(
                                  height: 1,
                                  thickness: tokens.borderWidth,
                                  color: colors.outlineVariant,
                                ),
                              ),
                              _sectionLabel(context, 'Overtime starts'),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  for (final entry in const [
                                    (OvertimeBasis.both, 'Cutoff or daily'),
                                    (OvertimeBasis.cutoff, 'After cutoff'),
                                    (OvertimeBasis.daily, 'Over daily hours'),
                                  ])
                                    _OvertimeChip(
                                      label: entry.$2,
                                      selected: basis == entry.$1,
                                      onTap: () => onBasisChanged(entry.$1),
                                    ),
                                ],
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                child: Divider(
                                  height: 1,
                                  thickness: tokens.borderWidth,
                                  color: colors.outlineVariant,
                                ),
                              ),
                              _sectionLabel(context, 'Rounding'),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  for (final mins in const [
                                    1,
                                    5,
                                    10,
                                    15,
                                    30,
                                    60,
                                  ])
                                    _OvertimeChip(
                                      label: mins == 1 ? 'Exact' : '${mins}m',
                                      selected: rounding == mins,
                                      onTap: () => onRoundingChanged(mins),
                                    ),
                                ],
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                child: Divider(
                                  height: 1,
                                  thickness: tokens.borderWidth,
                                  color: colors.outlineVariant,
                                ),
                              ),
                              _sectionLabel(
                                context,
                                'Grace period',
                                value: grace == 0
                                    ? 'None'
                                    : _workDuration(
                                        grace * Duration.millisecondsPerMinute,
                                      ),
                              ),
                              const SizedBox(height: 8),
                              _stepper(
                                context,
                                minusLabel: '−5m',
                                plusLabel: '+5m',
                                onMinus: grace > 0
                                    ? () => onGraceChanged(grace - 5)
                                    : null,
                                onPlus: grace < 1440
                                    ? () => onGraceChanged(grace + 5)
                                    : null,
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                child: Divider(
                                  height: 1,
                                  thickness: tokens.borderWidth,
                                  color: colors.outlineVariant,
                                ),
                              ),
                              _sectionLabel(
                                context,
                                'Minimum overtime per day',
                                value: threshold == 0
                                    ? 'None'
                                    : _workDuration(
                                        threshold *
                                            Duration.millisecondsPerMinute,
                                      ),
                              ),
                              const SizedBox(height: 8),
                              _stepper(
                                context,
                                minusLabel: '−15m',
                                plusLabel: '+15m',
                                onMinus: threshold > 0
                                    ? () => onThresholdChanged(threshold - 15)
                                    : null,
                                onPlus: threshold < 1440
                                    ? () => onThresholdChanged(threshold + 15)
                                    : null,
                              ),
                            ],
                          ),
                  ),
                ],
              ),
            ),
            const KeyboardScrollSpacer(),
          ],
        ),
      ),
    );
  }
}

class _CreateOvertimeBatchScreen extends ConsumerStatefulWidget {
  const _CreateOvertimeBatchScreen(this.initial, {this.existingBatchId});
  final AppData initial;
  final String? existingBatchId;

  @override
  ConsumerState<_CreateOvertimeBatchScreen> createState() =>
      _CreateOvertimeBatchScreenState();
}

class _CreateOvertimeBatchScreenState
    extends ConsumerState<_CreateOvertimeBatchScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();
  final Set<String> _selectedIds = {};
  final Set<String> _markingDays = {};
  String _month = 'All months';
  String _kind = 'All types';
  bool _withNotesOnly = false;
  bool _includeZeroOt = false;
  bool _creating = false;

  bool get _addingToExisting => widget.existingBatchId != null;

  @override
  void dispose() {
    _nameController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  bool get _hasActiveFilters =>
      _month != 'All months' ||
      _kind != 'All types' ||
      _withNotesOnly ||
      _includeZeroOt ||
      _searchController.text.trim().isNotEmpty;

  void _resetFilters() {
    setState(() {
      _month = 'All months';
      _kind = 'All types';
      _withNotesOnly = false;
      _includeZeroOt = false;
      _searchController.clear();
    });
  }

  Future<void> _markAllDayOt(Session session) async {
    if (_markingDays.contains(session.day)) return;
    setState(() => _markingDays.add(session.day));
    await guarded(context, () async {
      final changed = await ref.read(databaseProvider).setAllDayOvertimeDates({
        session.day,
      }, enabled: true);
      if (!mounted) return;
      if (changed > 0) {
        dataToast(context, 'All-day overtime', DataAction.saved);
      }
      setState(() => _selectedIds.add(session.id));
    });
    if (mounted) {
      setState(() => _markingDays.remove(session.day));
    }
  }

  Future<void> _create(Set<String> ids) async {
    if (_creating || ids.isEmpty) return;
    setState(() => _creating = true);
    await guarded(context, () async {
      final db = ref.read(databaseProvider);
      if (_addingToExisting) {
        await db.addSessionsToOvertimeBatch(widget.existingBatchId!, ids);
        if (!mounted) return;
        dataToast(context, 'Overtime batch', DataAction.updated);
      } else {
        await db.createOvertimeBatch(ids, name: _nameController.text);
        if (!mounted) return;
        dataToast(context, 'Overtime batch', DataAction.saved);
      }
      Navigator.pop(context, true);
    });
    if (mounted) setState(() => _creating = false);
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(dataProvider).value ?? widget.initial;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final tokens = Design.styleOf(context);
    final pillRadius = (tokens.controlRadius - 2).clamp(4.0, 20.0);
    final policy = data.workPolicy;
    final rateCurrency = policy.hourlyRateCurrency ?? data.currency;

    final basePool =
        data.sessions
            .where(
              (s) =>
                  WorkLedger.complete(s) &&
                  data.work.sessions[s.id]?.batchId == null,
            )
            .toList()
          ..sort((a, b) => b.started.compareTo(a.started));
    final otReadyPool = basePool
        .where((s) => (data.workLedger.bySession[s.id]?.overtime ?? 0) > 0)
        .toList();
    final visiblePool = _includeZeroOt ? basePool : otReadyPool;
    final months = {for (final s in basePool) s.day.substring(0, 7)}.toList()
      ..sort((a, b) => b.compareTo(a));
    final types = {for (final s in basePool) s.kind}.toList()..sort();
    final effectiveMonth = _month == 'All months' || months.contains(_month)
        ? _month
        : 'All months';
    final effectiveKind = _kind == 'All types' || types.contains(_kind)
        ? _kind
        : 'All types';
    final q = _searchController.text.trim().toLowerCase();
    final filtered = visiblePool.where((s) {
      if (effectiveMonth != 'All months' && !s.day.startsWith(effectiveMonth)) {
        return false;
      }
      if (effectiveKind != 'All types' && s.kind != effectiveKind) {
        return false;
      }
      if (_withNotesOnly && s.note.trim().isEmpty) {
        return false;
      }
      if (q.isNotEmpty) {
        final fullDate = DateFormat('EEE, d MMM yyyy')
            .format(calendarDate(s.day));
        final haystack =
            '${s.note} ${s.day} ${s.kind} $fullDate ${sessionDate(data, s)}'
                .toLowerCase();
        if (!haystack.contains(q)) return false;
      }
      return true;
    }).toList();

    final otReadyIds = {for (final s in otReadyPool) s.id};
    final selectedIds = _selectedIds.intersection(otReadyIds);
    final selectedSessions = otReadyPool
        .where((s) => selectedIds.contains(s.id))
        .toList();
    final selectedOtMs = data.workLedger.combined(selectedSessions).overtime;
    final selectedEstPay = policy.hourlyRate > 0
        ? policy.estimatedPay(selectedOtMs)
        : 0;
    final selectableFilteredIds = {
      for (final s in filtered)
        if (otReadyIds.contains(s.id)) s.id,
    };
    final allSelectableFilteredSelected =
        selectableFilteredIds.isNotEmpty &&
        selectableFilteredIds.every(selectedIds.contains);

    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: Stack(
        children: [
          const Positioned.fill(child: CanvasBackground()),
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: Row(
                    children: [
                      GlassCircleButton(
                        tooltip: _addingToExisting
                            ? 'Back to batch'
                            : 'Back to Batches',
                        icon: LucideIcons.arrowLeft,
                        onPressed: withFeedback(() => Navigator.pop(context))!,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Semantics(
                              header: true,
                              child: Text(
                                _addingToExisting
                                    ? 'Add to ${data.batchName(widget.existingBatchId!)}'
                                    : 'Create a Batch',
                                style: theme.textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -0.5,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      AnimatedContainer(
                        duration: Motion.duration(context, 160),
                        curve: Motion.curve,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: selectedIds.isNotEmpty
                              ? tokens.positiveColor.withValues(
                                  alpha: dark ? .16 : .10,
                                )
                              : colors.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(pillRadius),
                          border: Border.all(
                            color: selectedIds.isNotEmpty
                                ? tokens.positiveColor.withValues(
                                    alpha: dark ? .42 : .30,
                                  )
                                : colors.outlineVariant,
                            width: tokens.borderWidth,
                          ),
                        ),
                        child: Text(
                          '${selectedIds.length} · ${_workDuration(selectedOtMs)} OT',
                          style: theme.textTheme.labelMedium?.copyWith(
                            fontFamily: 'Geist Mono',
                            fontFeatures: const [FontFeature.tabularFigures()],
                            color: selectedIds.isNotEmpty
                                ? tokens.positiveColor
                                : colors.onSurfaceVariant,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (!_addingToExisting) ...[
                        TextField(
                          controller: _nameController,
                          maxLength: 60,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: const InputDecoration(
                            labelText: 'Batch name (optional)',
                            hintText: 'e.g. December OT',
                            isDense: true,
                            counterText: '',
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                      TextField(
                        controller: _searchController,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          hintText: 'Search notes, date, or type...',
                          isDense: true,
                          prefixIcon: Icon(
                            LucideIcons.search,
                            size: 16,
                            color: colors.onSurfaceVariant,
                          ),
                          prefixIconConstraints: const BoxConstraints(
                            minWidth: 38,
                            minHeight: 38,
                          ),
                          suffixIcon: _searchController.text.isEmpty
                              ? null
                              : IconButton(
                                  tooltip: 'Clear search',
                                  onPressed: withFeedback(() {
                                    _searchController.clear();
                                    setState(() {});
                                  }),
                                  icon: const Icon(LucideIcons.x, size: 15),
                                ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            Builder(
                              builder: (anchor) => _OvertimeChip(
                                label: effectiveMonth == 'All months'
                                    ? 'Month'
                                    : effectiveMonth,
                                icon: LucideIcons.calendar,
                                selected: effectiveMonth != 'All months',
                                onTap: months.isEmpty
                                    ? null
                                    : () async {
                                        final chosen =
                                            await showChoiceMenu<String>(
                                              anchor,
                                              choices: {
                                                'All months': 'All months',
                                                for (final m in months) m: m,
                                              },
                                              selected: effectiveMonth,
                                            );
                                        if (chosen != null && mounted) {
                                          setState(() => _month = chosen);
                                        }
                                      },
                              ),
                            ),
                            const SizedBox(width: 6),
                            Builder(
                              builder: (anchor) => _OvertimeChip(
                                label: effectiveKind == 'All types'
                                    ? 'Type'
                                    : effectiveKind,
                                icon: LucideIcons.tag,
                                selected: effectiveKind != 'All types',
                                onTap: types.isEmpty
                                    ? null
                                    : () async {
                                        final chosen =
                                            await showChoiceMenu<String>(
                                              anchor,
                                              choices: {
                                                'All types': 'All types',
                                                for (final t in types) t: t,
                                              },
                                              selected: effectiveKind,
                                            );
                                        if (chosen != null && mounted) {
                                          setState(() => _kind = chosen);
                                        }
                                      },
                              ),
                            ),
                            const SizedBox(width: 6),
                            _OvertimeChip(
                              label: 'With notes',
                              icon: LucideIcons.stickyNote,
                              selected: _withNotesOnly,
                              onTap: () => setState(
                                () => _withNotesOnly = !_withNotesOnly,
                              ),
                            ),
                            const SizedBox(width: 6),
                            _OvertimeChip(
                              label: 'Include 0m OT',
                              icon: LucideIcons.clock,
                              selected: _includeZeroOt,
                              onTap: () => setState(
                                () => _includeZeroOt = !_includeZeroOt,
                              ),
                            ),
                            if (_hasActiveFilters) ...[
                              const SizedBox(width: 6),
                              _OvertimeChip(
                                label: 'Reset',
                                icon: LucideIcons.rotateCcw,
                                selected: false,
                                onTap: _resetFilters,
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Showing ${filtered.length} of ${visiblePool.length}',
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontFamily: 'Geist Mono',
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                                color: colors.onSurfaceVariant,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          if (selectableFilteredIds.isNotEmpty)
                            TextButton(
                              style: TextButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                minimumSize: const Size(0, 30),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                ),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              onPressed: withFeedback(() {
                                setState(() {
                                  if (allSelectableFilteredSelected) {
                                    _selectedIds.removeAll(
                                      selectableFilteredIds,
                                    );
                                  } else {
                                    _selectedIds.addAll(selectableFilteredIds);
                                  }
                                });
                              }),
                              child: Text(
                                allSelectableFilteredSelected
                                    ? 'Clear'
                                    : 'Select visible',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                Divider(
                  height: 1,
                  thickness: tokens.borderWidth,
                  color: colors.outlineVariant.withValues(alpha: .75),
                ),
                Expanded(
                  child: KeyboardFocusRevealer(
                    child: filtered.isEmpty
                        ? Center(
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.all(20),
                              child: Container(
                                padding: const EdgeInsets.all(20),
                                decoration: BoxDecoration(
                                  color: colors.surface,
                                  borderRadius: BorderRadius.circular(
                                    tokens.cardRadius,
                                  ),
                                  border: Border.all(
                                    color: colors.outlineVariant,
                                    width: tokens.borderWidth,
                                  ),
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      _hasActiveFilters
                                          ? 'No sessions match your filters.'
                                          : basePool.isNotEmpty &&
                                                !_includeZeroOt
                                          ? 'No unbatched sessions with overtime yet.'
                                          : 'No completed unbatched sessions available.',
                                      textAlign: TextAlign.center,
                                      style: theme.textTheme.bodyMedium
                                          ?.copyWith(
                                            color: colors.onSurfaceVariant,
                                          ),
                                    ),
                                    const SizedBox(height: 12),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      alignment: WrapAlignment.center,
                                      children: [
                                        if (_hasActiveFilters)
                                          _OvertimeChip(
                                            label: 'Reset filters',
                                            icon: LucideIcons.rotateCcw,
                                            selected: false,
                                            onTap: _resetFilters,
                                          ),
                                        if (basePool.isNotEmpty &&
                                            !_includeZeroOt)
                                          _OvertimeChip(
                                            label: 'Include 0m OT',
                                            icon: LucideIcons.clock,
                                            selected: false,
                                            onTap: () => setState(
                                              () => _includeZeroOt = true,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.only(bottom: 20),
                            itemCount: filtered.length + 1,
                            separatorBuilder: (_, idx) =>
                                idx >= filtered.length - 1
                                ? const SizedBox.shrink()
                                : Divider(
                                    height: 1,
                                    thickness: tokens.borderWidth,
                                    indent: 16,
                                    endIndent: 16,
                                    color: colors.outlineVariant.withValues(
                                      alpha: dark ? .70 : .80,
                                    ),
                                  ),
                            itemBuilder: (context, index) {
                              if (index == filtered.length) {
                                return const KeyboardScrollSpacer();
                              }
                              final s = filtered[index];
                              final otMs =
                                  data.workLedger.bySession[s.id]?.overtime ??
                                  0;
                              final est = policy.hourlyRate > 0
                                  ? policy.estimatedPay(otMs)
                                  : 0;
                              return _BatchPickerSessionRow(
                                data: data,
                                session: s,
                                overtimeMs: otMs,
                                estimatedPay: est,
                                rateCurrency: rateCurrency,
                                selected: selectedIds.contains(s.id),
                                markingAllDay: _markingDays.contains(s.day),
                                onToggle: () => setState(() {
                                  if (!_selectedIds.remove(s.id)) {
                                    _selectedIds.add(s.id);
                                  }
                                }),
                                onMarkAllDayOt: () => _markAllDayOt(s),
                              );
                            },
                          ),
                  ),
                ),
                Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: colors.surface,
                    border: Border(
                      top: BorderSide(
                        color: colors.outlineVariant,
                        width: tokens.borderWidth,
                      ),
                    ),
                  ),
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (selectedEstPay > 0) ...[
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text(
                            'Estimated pay · ${money(selectedEstPay, rateCurrency)}',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontFamily: 'Geist Mono',
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                              color: tokens.positiveColor,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                      AppButton(
                        label: selectedIds.isEmpty
                            ? (_addingToExisting
                                  ? 'Select sessions to add'
                                  : 'Select sessions to batch')
                            : _addingToExisting
                            ? 'Add to batch (${selectedIds.length}) · ${_workDuration(selectedOtMs)} OT'
                            : 'Create batch (${selectedIds.length}) · ${_workDuration(selectedOtMs)} OT',
                        busy: _creating,
                        onPressed: selectedIds.isEmpty || _creating
                            ? null
                            : () => _create(selectedIds),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BatchPickerSessionRow extends StatelessWidget {
  const _BatchPickerSessionRow({
    required this.data,
    required this.session,
    required this.overtimeMs,
    required this.estimatedPay,
    required this.rateCurrency,
    required this.selected,
    required this.markingAllDay,
    required this.onToggle,
    required this.onMarkAllDayOt,
  });

  final AppData data;
  final Session session;
  final int overtimeMs;
  final int estimatedPay;
  final String rateCurrency;
  final bool selected;
  final bool markingAllDay;
  final VoidCallback onToggle;
  final VoidCallback onMarkAllDayOt;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final tokens = Design.styleOf(context);
    final chipRadius = (tokens.controlRadius - 4).clamp(4.0, 16.0);
    final selectable = overtimeMs > 0;
    final note = session.note.trim();

    return Material(
      color: selected
          ? colors.primary.withValues(alpha: dark ? .12 : .07)
          : Colors.transparent,
      child: InkWell(
        onTap: selectable ? withFeedback(onToggle) : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
          child: Opacity(
            opacity: selectable ? 1.0 : 0.72,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: AnimatedContainer(
                    duration: Motion.duration(context, 160),
                    curve: Motion.curve,
                    width: 21,
                    height: 21,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: selected ? colors.primary : Colors.transparent,
                      border: Border.all(
                        width: 1.5,
                        color: selected
                            ? colors.primary
                            : selectable
                            ? colors.outline
                            : colors.outlineVariant,
                      ),
                    ),
                    child: selected
                        ? Icon(
                            LucideIcons.check,
                            size: 13,
                            color: colors.onPrimary,
                          )
                        : null,
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 3,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            DateFormat('EEE, d MMM yyyy')
                                .format(calendarDate(session.day)),
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              color: colors.surfaceContainerLow,
                              borderRadius: BorderRadius.circular(chipRadius),
                              border: Border.all(
                                color: colors.outlineVariant,
                                width: tokens.borderWidth,
                              ),
                            ),
                            child: Text(
                              session.kind,
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${clockTime(data, session.started)}–${clockTime(data, session.ended!)}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontFamily: 'Geist Mono',
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: colors.onSurfaceVariant,
                          fontSize: 11.5,
                        ),
                      ),
                      if (note.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Icon(
                                LucideIcons.stickyNote,
                                size: 12,
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(width: 5),
                            Expanded(
                              child: Text(
                                note,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  fontSize: 12,
                                  color: colors.onSurface,
                                  height: 1.25,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                      if (!selectable) ...[
                        const SizedBox(height: 6),
                        SkeletonValue(
                          loading: markingAllDay,
                          semanticsLabel: 'Marking all-day overtime',
                          child: _OvertimeChip(
                            label: 'Mark all-day OT',
                            icon: LucideIcons.calendarCheck2,
                            selected: false,
                            onTap: markingAllDay ? null : onMarkAllDayOt,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      selectable ? '+${_workDuration(overtimeMs)} OT' : '0m OT',
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontFamily: 'Geist Mono',
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: selectable
                            ? tokens.positiveColor
                            : colors.onSurfaceVariant,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (estimatedPay > 0) ...[
                      const SizedBox(height: 2),
                      Text(
                        money(estimatedPay, rateCurrency),
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontFamily: 'Geist Mono',
                          fontFeatures: const [FontFeature.tabularFigures()],
                          fontSize: 10.5,
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

enum _OvertimeDateMode { cutoff, allDay, timeRange }

class _AddOvertimeDateScreen extends ConsumerStatefulWidget {
  const _AddOvertimeDateScreen(this.initial);
  final AppData initial;

  @override
  ConsumerState<_AddOvertimeDateScreen> createState() =>
      _AddOvertimeDateScreenState();
}

class _AddOvertimeDateScreenState
    extends ConsumerState<_AddOvertimeDateScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openSheet(AppData data, {String? day}) async {
    final saved = await panel<bool>(
      context,
      day == null
          ? _OvertimeDateSheet(data)
          : _OvertimeDateSheet.forDay(
              data,
              date: data.workPolicy.overtimeDates[day],
              initialDay: day,
            ),
    );
    if (saved == true && mounted) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(dataProvider).value ?? widget.initial;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final tokens = Design.styleOf(context);
    final pillRadius = (tokens.controlRadius - 2).clamp(4.0, 20.0);
    final chipRadius = (tokens.controlRadius - 4).clamp(4.0, 16.0);

    final allCompleted = data.sessions.where(WorkLedger.complete).toList()
      ..sort((a, b) {
        final byDay = b.day.compareTo(a.day);
        if (byDay != 0) return byDay;
        final byStart = b.started.compareTo(a.started);
        if (byStart != 0) return byStart;
        return b.id.compareTo(a.id);
      });
    final q = _searchController.text.trim().toLowerCase();
    final filtered = q.isEmpty
        ? allCompleted
        : allCompleted.where((s) {
            final fullDate = DateFormat('EEE, d MMM yyyy')
                .format(calendarDate(s.day));
            final haystack =
                '${s.note} ${s.day} ${s.kind} $fullDate ${sessionDate(data, s)}'
                    .toLowerCase();
            return haystack.contains(q);
          }).toList();
    final availableCount = allCompleted
        .where((s) => (data.hoursFor(s.id)?.overtime ?? 0) <= 0)
        .length;

    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: Stack(
        children: [
          const Positioned.fill(child: CanvasBackground()),
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: Row(
                    children: [
                      GlassCircleButton(
                        tooltip: 'Back to Dates',
                        icon: LucideIcons.arrowLeft,
                        onPressed: withFeedback(() => Navigator.pop(context))!,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Semantics(
                              header: true,
                              child: Text(
                                'Add date',
                                style: theme.textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -0.5,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: availableCount > 0
                              ? tokens.positiveColor.withValues(
                                  alpha: dark ? .16 : .10,
                                )
                              : colors.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(pillRadius),
                          border: Border.all(
                            color: availableCount > 0
                                ? tokens.positiveColor.withValues(
                                    alpha: dark ? .42 : .30,
                                  )
                                : colors.outlineVariant,
                            width: tokens.borderWidth,
                          ),
                        ),
                        child: Text(
                          '$availableCount available',
                          style: theme.textTheme.labelMedium?.copyWith(
                            fontFamily: 'Geist Mono',
                            fontFeatures: const [FontFeature.tabularFigures()],
                            color: availableCount > 0
                                ? tokens.positiveColor
                                : colors.onSurfaceVariant,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (allCompleted.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextField(
                          controller: _searchController,
                          onChanged: (_) => setState(() {}),
                          decoration: InputDecoration(
                            hintText: 'Search notes, date, or type...',
                            isDense: true,
                            prefixIcon: Icon(
                              LucideIcons.search,
                              size: 16,
                              color: colors.onSurfaceVariant,
                            ),
                            prefixIconConstraints: const BoxConstraints(
                              minWidth: 38,
                              minHeight: 38,
                            ),
                            suffixIcon: _searchController.text.isEmpty
                                ? null
                                : IconButton(
                                    tooltip: 'Clear search',
                                    onPressed: withFeedback(() {
                                      _searchController.clear();
                                      setState(() {});
                                    }),
                                    icon: const Icon(LucideIcons.x, size: 15),
                                  ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            _OvertimeChip(
                              label: 'Pick any date',
                              icon: LucideIcons.calendarPlus,
                              selected: false,
                              onTap: () => _openSheet(data),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Showing ${filtered.length} of ${allCompleted.length}',
                                textAlign: TextAlign.end,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  fontFamily: 'Geist Mono',
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                  color: colors.onSurfaceVariant,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Divider(
                    height: 1,
                    thickness: tokens.borderWidth,
                    color: colors.outlineVariant.withValues(alpha: .75),
                  ),
                ],
                Expanded(
                  child: KeyboardFocusRevealer(
                    child: filtered.isEmpty
                        ? Center(
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.all(20),
                              child: Container(
                                padding: const EdgeInsets.all(20),
                                decoration: BoxDecoration(
                                  color: colors.surface,
                                  borderRadius: BorderRadius.circular(
                                    tokens.cardRadius,
                                  ),
                                  border: Border.all(
                                    color: colors.outlineVariant,
                                    width: tokens.borderWidth,
                                  ),
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      q.isNotEmpty
                                          ? 'No sessions match your search.'
                                          : 'No completed sessions yet.',
                                      textAlign: TextAlign.center,
                                      style: theme.textTheme.bodyMedium
                                          ?.copyWith(
                                            color: colors.onSurfaceVariant,
                                          ),
                                    ),
                                    const SizedBox(height: 12),
                                    _OvertimeChip(
                                      label: q.isNotEmpty
                                          ? 'Clear search'
                                          : 'Pick any date',
                                      icon: q.isNotEmpty
                                          ? LucideIcons.rotateCcw
                                          : LucideIcons.calendarPlus,
                                      selected: false,
                                      onTap: q.isNotEmpty
                                          ? () {
                                              _searchController.clear();
                                              setState(() {});
                                            }
                                          : () => _openSheet(data),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.only(bottom: 20),
                            itemCount: filtered.length + 1,
                            separatorBuilder: (_, idx) =>
                                idx >= filtered.length - 1
                                ? const SizedBox.shrink()
                                : Divider(
                                    height: 1,
                                    thickness: tokens.borderWidth,
                                    indent: 16,
                                    endIndent: 16,
                                    color: colors.outlineVariant.withValues(
                                      alpha: dark ? .70 : .80,
                                    ),
                                  ),
                            itemBuilder: (context, index) {
                              if (index == filtered.length) {
                                return const KeyboardScrollSpacer();
                              }
                              final s = filtered[index];
                              final otMs = data.hoursFor(s.id)?.overtime ?? 0;
                              final hasOt = otMs > 0;
                              final note = s.note.trim();
                              return Semantics(
                                button: true,
                                hint: hasOt
                                    ? 'Already shown in Overtime dates'
                                    : 'Configure overtime for this date',
                                child: Material(
                                  color: Colors.transparent,
                                  child: InkWell(
                                    onTap: withFeedback(() {
                                      if (hasOt) {
                                        toast(
                                          context,
                                          'Already shown in Overtime dates.',
                                          icon: LucideIcons.info,
                                        );
                                        return;
                                      }
                                      _openSheet(data, day: s.day);
                                    }),
                                    child: Opacity(
                                      opacity: hasOt ? 0.42 : 1.0,
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 16,
                                          vertical: 12,
                                        ),
                                        child: Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Wrap(
                                                    spacing: 6,
                                                    runSpacing: 3,
                                                    crossAxisAlignment:
                                                        WrapCrossAlignment
                                                            .center,
                                                    children: [
                                                      Text(
                                                        _overtimeDayLabel(
                                                          s.day,
                                                        ),
                                                        style: theme
                                                            .textTheme
                                                            .titleSmall
                                                            ?.copyWith(
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w700,
                                                              color: hasOt
                                                                  ? colors
                                                                        .onSurfaceVariant
                                                                  : colors
                                                                        .onSurface,
                                                            ),
                                                      ),
                                                      Container(
                                                        padding:
                                                            const EdgeInsets.symmetric(
                                                              horizontal: 6,
                                                              vertical: 1.5,
                                                            ),
                                                        decoration: BoxDecoration(
                                                          color: colors
                                                              .surfaceContainerLow,
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                chipRadius,
                                                              ),
                                                          border: Border.all(
                                                            color: colors
                                                                .outlineVariant,
                                                            width: tokens
                                                                .borderWidth,
                                                          ),
                                                        ),
                                                        child: Text(
                                                          s.kind,
                                                          style: theme
                                                              .textTheme
                                                              .labelSmall
                                                              ?.copyWith(
                                                                fontSize: 10,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w600,
                                                                color: colors
                                                                    .onSurfaceVariant,
                                                              ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                  const SizedBox(height: 2),
                                                  Text(
                                                    '${clockTime(data, s.started)}–${clockTime(data, s.ended!)}',
                                                    style: theme
                                                        .textTheme
                                                        .bodySmall
                                                        ?.copyWith(
                                                          fontFamily:
                                                              'Geist Mono',
                                                          fontFeatures: const [
                                                            FontFeature.tabularFigures(),
                                                          ],
                                                          color: colors
                                                              .onSurfaceVariant,
                                                          fontSize: 11.5,
                                                        ),
                                                  ),
                                                  if (note.isNotEmpty) ...[
                                                    const SizedBox(height: 4),
                                                    Row(
                                                      children: [
                                                        Icon(
                                                          LucideIcons
                                                              .stickyNote,
                                                          size: 11.5,
                                                          color: colors
                                                              .onSurfaceVariant,
                                                        ),
                                                        const SizedBox(
                                                          width: 4,
                                                        ),
                                                        Expanded(
                                                          child: Text(
                                                            note,
                                                            maxLines: 2,
                                                            overflow:
                                                                TextOverflow
                                                                    .ellipsis,
                                                            style: theme
                                                                .textTheme
                                                                .bodySmall
                                                                ?.copyWith(
                                                                  fontSize: 12,
                                                                  color: hasOt
                                                                      ? colors
                                                                            .onSurfaceVariant
                                                                      : colors
                                                                            .onSurface,
                                                                ),
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ],
                                                ],
                                              ),
                                            ),
                                            const SizedBox(width: 10),
                                            Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.end,
                                              children: [
                                                Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 7,
                                                        vertical: 3,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color: colors
                                                        .surfaceContainerLow,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          chipRadius,
                                                        ),
                                                    border: Border.all(
                                                      color:
                                                          colors.outlineVariant,
                                                      width: tokens.borderWidth,
                                                    ),
                                                  ),
                                                  child: Text(
                                                    hasOt
                                                        ? 'In Dates · ${_workDuration(otMs)} OT'
                                                        : '0m OT',
                                                    style: theme
                                                        .textTheme
                                                        .labelSmall
                                                        ?.copyWith(
                                                          fontFamily:
                                                              'Geist Mono',
                                                          fontFeatures: const [
                                                            FontFeature.tabularFigures(),
                                                          ],
                                                          fontSize: 10.5,
                                                          color: colors
                                                              .onSurfaceVariant,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                        ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _OvertimeWindowBar extends StatelessWidget {
  const _OvertimeWindowBar({
    required this.start,
    required this.end,
    required this.is12Hour,
  });

  final int start;
  final int end;
  final bool is12Hour;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final valid = end > start;
    final duration = Motion.duration(context, 180);
    final captionStyle = theme.textTheme.labelSmall?.copyWith(
      fontFamily: 'Geist Mono',
      fontFeatures: const [FontFeature.tabularFigures()],
      color: colors.onSurfaceVariant,
      fontSize: 10,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final left = (math.min(start, end) / 1440.0) * width;
            final rawWidth = ((end - start).abs() / 1440.0) * width;
            final barWidth = math.min(
              width - left,
              math.max(valid ? 4.0 : 6.0, rawWidth),
            );
            return SizedBox(
              height: 6,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: colors.surfaceContainerHigh,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  AnimatedPositioned(
                    duration: duration,
                    curve: Motion.curve,
                    left: left,
                    width: barWidth,
                    top: 0,
                    bottom: 0,
                    child: AnimatedContainer(
                      duration: duration,
                      curve: Motion.curve,
                      decoration: BoxDecoration(
                        color: valid ? colors.primary : colors.error,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 3),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(is12Hour ? '12 AM' : '00:00', style: captionStyle),
            Text(is12Hour ? '12 PM' : '12:00', style: captionStyle),
            Text(is12Hour ? '12 AM' : '24:00', style: captionStyle),
          ],
        ),
      ],
    );
  }
}

class _OvertimeModeToggle extends StatelessWidget {
  const _OvertimeModeToggle({required this.mode, required this.onChanged});

  final _OvertimeDateMode mode;
  final ValueChanged<_OvertimeDateMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tokens = Design.styleOf(context);
    final innerRadius = (tokens.controlRadius - 3).clamp(4.0, 20.0);
    final duration = Motion.duration(context, 180);
    Widget segment(String label, _OvertimeDateMode value) {
      final selected = mode == value;
      return Expanded(
        child: Semantics(
          button: true,
          selected: selected,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: withFeedback(() => onChanged(value)),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 38),
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: AnimatedDefaultTextStyle(
                      duration: duration,
                      curve: Motion.curve,
                      style: (theme.textTheme.labelLarge ?? const TextStyle())
                          .copyWith(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: selected
                                ? colors.onSurface
                                : colors.onSurfaceVariant,
                          ),
                      child: Text(label, maxLines: 1),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(tokens.controlRadius),
        border: Border.all(
          color: colors.outlineVariant,
          width: tokens.borderWidth,
        ),
      ),
      child: ElasticSegmentedTrack(
        count: 3,
        index: mode.index,
        radius: innerRadius,
        color: colors.surface,
        borderColor: colors.outlineVariant,
        borderWidth: tokens.borderWidth,
        child: Row(
          children: [
            segment('Cutoff', _OvertimeDateMode.cutoff),
            segment('All day', _OvertimeDateMode.allDay),
            segment('Time range', _OvertimeDateMode.timeRange),
          ],
        ),
      ),
    );
  }
}

class _OvertimeTimeCard extends StatelessWidget {
  const _OvertimeTimeCard({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tokens = Design.styleOf(context);
    return Semantics(
      button: true,
      label: '$label $value',
      child: _OvertimePressScale(
        builder: (onHighlightChanged) => Material(
          color: colors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(tokens.controlRadius),
            side: BorderSide(
              color: colors.outlineVariant,
              width: tokens.borderWidth,
            ),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(tokens.controlRadius),
            onHighlightChanged: onTap == null ? null : onHighlightChanged,
            onTap: onTap == null ? null : withFeedback(onTap),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      value,
                      maxLines: 1,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontFamily: 'Geist Mono',
                        fontFeatures: const [FontFeature.tabularFigures()],
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _OvertimeDateSheet extends ConsumerStatefulWidget {
  const _OvertimeDateSheet(this.data)
    : date = null,
      initialDay = null,
      defaultToCutoff = false;

  const _OvertimeDateSheet.forDay(
    this.data, {
    this.date,
    required this.initialDay,
    this.defaultToCutoff = false,
  });

  final AppData data;
  final OvertimeDate? date;
  final String? initialDay;
  final bool defaultToCutoff;

  @override
  ConsumerState<_OvertimeDateSheet> createState() => _OvertimeDateSheetState();
}

String _firstAvailableDay(AppData data) {
  final configured = data.workPolicy.overtimeDates;
  var candidate = DateTime.now();
  while (configured.containsKey(dayKey(candidate))) {
    candidate = calendarOffset(candidate, 1);
  }
  return dayKey(candidate);
}

class _OvertimeDateSheetState extends ConsumerState<_OvertimeDateSheet> {
  late String day =
      widget.date?.day ??
      widget.initialDay ??
      _recordedDateOptions(widget.data).firstOrNull?.day ??
      _firstAvailableDay(widget.data);
  late _OvertimeDateMode mode = widget.date != null
      ? (widget.date!.allDay
            ? _OvertimeDateMode.allDay
            : widget.date!.endMinute == 1440
            ? _OvertimeDateMode.cutoff
            : _OvertimeDateMode.timeRange)
      : (widget.defaultToCutoff
            ? _OvertimeDateMode.cutoff
            : _OvertimeDateMode.allDay);
  late var start = widget.date?.startMinute ?? widget.data.workPolicy.cutoff;
  late var end =
      widget.date?.endMinute ??
      (mode == _OvertimeDateMode.cutoff ? 1440 : math.min(start + 60, 1440));
  bool saving = false, removing = false;
  bool get busy => saving || removing;

  OvertimeDate _candidate() => switch (mode) {
    _OvertimeDateMode.allDay => OvertimeDate(day),
    _OvertimeDateMode.cutoff => OvertimeDate(
      day,
      startMinute: start,
      endMinute: 1440,
    ),
    _OvertimeDateMode.timeRange => OvertimeDate(
      day,
      startMinute: start,
      endMinute: end,
    ),
  };

  Future<void> _pickDate() async {
    if (busy) return;
    final selected = calendarDate(day);
    final chosen = await showWheelDatePicker(
      context: context,
      initialDate: selected,
      firstDate: DateTime(math.min(selected.year, 2000)),
      lastDate: DateTime(math.max(selected.year, 2100), 12, 31),
    );
    if (chosen == null || !mounted) return;
    final chosenDay = dayKey(chosen);
    final liveData = ref.read(dataProvider).value ?? widget.data;
    final allowedExisting =
        chosenDay == widget.date?.day || chosenDay == widget.initialDay;
    if (!allowedExisting &&
        liveData.workPolicy.overtimeDates.containsKey(chosenDay)) {
      toast(
        context,
        'This date already has an overtime rule. Open it to edit.',
        error: true,
      );
      return;
    }
    setState(() => day = chosenDay);
  }

  Future<void> _pickTime({required bool starts}) async {
    if (busy) return;
    final initial = starts ? start : end;
    final chosen = await showWheelTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: initial ~/ 60 % 24, minute: initial % 60),
    );
    if (chosen == null || !mounted) return;
    final minute = chosen.hour * 60 + chosen.minute;
    setState(() {
      if (starts) {
        start = minute;
      } else {
        end = minute == 0 ? 1440 : minute;
      }
    });
  }

  Future<void> _save() async {
    final validRange = mode == _OvertimeDateMode.cutoff
        ? start < 1440
        : mode == _OvertimeDateMode.allDay || end > start;
    if (busy || !validRange) return;
    setState(() => saving = true);
    await guarded(context, () async {
      final liveData = ref.read(dataProvider).value ?? widget.data;
      final saved = _candidate();
      final previousDay =
          widget.date?.day ??
          (liveData.workPolicy.overtimeDates.containsKey(day) &&
                  widget.initialDay == day
              ? day
              : null);
      await ref
          .read(databaseProvider)
          .saveOvertimeDate(saved, previousDay: previousDay);
      if (!mounted) return;
      dataToast(
        context,
        'Overtime date',
        previousDay == null ? DataAction.saved : DataAction.updated,
      );
      Navigator.pop(context, true);
    });
    if (mounted) setState(() => saving = false);
  }

  Future<void> _remove() async {
    if (busy) return;
    final confirmed = await confirm(
      context,
      'Remove overtime date?',
      'The usual work policy will apply to this date. Existing batches keep their saved rules.',
      action: 'Remove',
    );
    if (!confirmed || !mounted) return;
    setState(() => removing = true);
    await guarded(context, () async {
      final removed = await ref
          .read(databaseProvider)
          .removeOvertimeDate(widget.date!.day);
      if (!mounted) return;
      if (removed) dataToast(context, 'Overtime date', DataAction.deleted);
      Navigator.pop(context, true);
    });
    if (mounted) setState(() => removing = false);
  }

  @override
  Widget build(BuildContext context) {
    final liveData = ref.watch(dataProvider).value ?? widget.data;
    final options = _recordedDateOptions(liveData, includeDay: day);
    final selectedOption = options.firstWhere((o) => o.day == day);
    options.remove(selectedOption);
    options.insert(0, selectedOption);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tokens = Design.styleOf(context);
    final pillRadius = (tokens.controlRadius - 2).clamp(4.0, 20.0);
    final validRange = mode == _OvertimeDateMode.cutoff
        ? start < 1440
        : mode == _OvertimeDateMode.allDay || end > start;
    final lengthLabel = mode == _OvertimeDateMode.timeRange && end > start
        ? _workDuration((end - start) * Duration.millisecondsPerMinute)
        : '';
    final previewOtMs = selectedOption.count > 0 && validRange
        ? _previewOvertimeForDate(liveData, _candidate())
        : 0;
    final policy = liveData.workPolicy;
    final rateCurrency = policy.hourlyRateCurrency ?? liveData.currency;
    final previewPay = policy.hourlyRate > 0
        ? policy.estimatedPay(previewOtMs)
        : 0;
    final previewText = previewOtMs > 0
        ? 'Preview · ${_workDuration(previewOtMs)} OT'
              '${previewPay > 0 ? ' (${money(previewPay, rateCurrency)})' : ''}'
        : 'Preview · 0m OT';

    final editingExistingOnDay =
        liveData.workPolicy.overtimeDates.containsKey(day) &&
        (widget.date?.day == day || widget.initialDay == day);
    final alreadyConfigured =
        !editingExistingOnDay &&
        liveData.workPolicy.overtimeDates.containsKey(day);
    final saveButton = AppButton(
      label: 'Save date',
      busy: saving,
      onPressed: busy || alreadyConfigured || !validRange ? null : _save,
    );
    final cutoffPresets = <int>{
      12 * 60,
      14 * 60,
      15 * 60,
      16 * 60,
      17 * 60,
      policy.cutoff,
    }.toList()..sort();

    Widget previewBanner(String message) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: BoxDecoration(
        color: previewOtMs > 0
            ? tokens.positiveColor.withValues(
                alpha: theme.brightness == Brightness.dark ? .12 : .07,
              )
            : colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(tokens.controlRadius),
        border: Border.all(
          color: previewOtMs > 0
              ? tokens.positiveColor.withValues(
                  alpha: theme.brightness == Brightness.dark ? .38 : .28,
                )
              : colors.outlineVariant,
          width: tokens.borderWidth,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              message,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            previewText,
            style: theme.textTheme.labelSmall?.copyWith(
              fontFamily: 'Geist Mono',
              fontFeatures: const [FontFeature.tabularFigures()],
              color: previewOtMs > 0
                  ? tokens.positiveColor
                  : colors.onSurfaceVariant,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );

    return PanelContent(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      header: PanelHeading(
        title: widget.date == null ? 'Add overtime date' : 'Edit overtime date',
      ),
      footer: widget.date == null
          ? saveButton
          : PanelActions(
              leading: AppIconAction(
                icon: LucideIcons.trash2,
                tooltip: 'Remove date',
                destructive: true,
                busy: removing,
                onPressed: busy ? null : _remove,
              ),
              children: [saveButton],
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _OvertimeChip(
                label: 'Choose date',
                selected: false,
                icon: LucideIcons.calendar,
                onTap: busy ? null : _pickDate,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: SingleChildScrollView(
                  key: ValueKey(day),
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (var i = 0; i < options.length; i++) ...[
                        if (i > 0) const SizedBox(width: 6),
                        _OvertimeChip(
                          label: _overtimeShortDay(options[i].day),
                          icon: LucideIcons.calendarDays,
                          selected: options[i].day == day,
                          onTap: busy
                              ? null
                              : () => setState(() => day = options[i].day),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Row(
            children: [
              Expanded(
                child: Text(
                  selectedOption.summary,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontSize: 11,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
              if (selectedOption.count == 0) ...[
                const SizedBox(width: 6),
                TextButton.icon(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    minimumSize: const Size(0, 32),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: busy
                      ? null
                      : withFeedback(
                          () => panel(
                            context,
                            SessionForm(data: liveData, day: day),
                          ),
                        ),
                  icon: const Icon(LucideIcons.plus, size: 13),
                  label: const Text(
                    'Add session',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ],
          ),
          if (alreadyConfigured) ...[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: colors.error.withValues(alpha: .08),
                borderRadius: BorderRadius.circular(pillRadius),
              ),
              child: Row(
                children: [
                  Icon(LucideIcons.circleAlert, size: 15, color: colors.error),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'This date already has an overtime rule. Open it to edit.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.error,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 6),
          IgnorePointer(
            ignoring: busy,
            child: _OvertimeModeToggle(
              mode: mode,
              onChanged: (value) {
                if (!busy && mode != value) {
                  setState(() {
                    mode = value;
                    if (value == _OvertimeDateMode.cutoff) {
                      end = 1440;
                    } else if (value == _OvertimeDateMode.timeRange &&
                        end <= start) {
                      end = math.min(start + 60, 1440);
                    }
                  });
                }
              },
            ),
          ),
          AnimatedSwitcher(
            duration: Motion.duration(context, 180),
            switchInCurve: Motion.curve,
            switchOutCurve: Motion.curve,
            layoutBuilder: (current, _) => current ?? const SizedBox.shrink(),
            child: switch (mode) {
              _OvertimeDateMode.allDay => Padding(
                key: const ValueKey('allDay'),
                padding: const EdgeInsets.only(top: 8),
                child: previewBanner('Recorded work counts as overtime.'),
              ),
              _OvertimeDateMode.cutoff => Column(
                key: const ValueKey('cutoff'),
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 8),
                  _OvertimeTimeCard(
                    label: 'Cutoff time',
                    value: _overtimeTimeLabel(liveData, start),
                    onTap: busy ? null : () => _pickTime(starts: true),
                  ),
                  const SizedBox(height: 6),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (var i = 0; i < cutoffPresets.length; i++) ...[
                          if (i > 0) const SizedBox(width: 6),
                          _OvertimeChip(
                            label: _overtimeTimeLabel(
                              liveData,
                              cutoffPresets[i],
                            ),
                            selected: start == cutoffPresets[i],
                            onTap: busy
                                ? null
                                : () =>
                                      setState(() => start = cutoffPresets[i]),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  _OvertimeWindowBar(
                    start: start,
                    end: 1440,
                    is12Hour: liveData.prefs['clockFormat'] == '12',
                  ),
                  const SizedBox(height: 6),
                  previewBanner(
                    'Work after ${_overtimeTimeLabel(liveData, start)} counts as overtime.',
                  ),
                ],
              ),
              _OvertimeDateMode.timeRange => Column(
                key: const ValueKey('timeRange'),
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _OvertimeTimeCard(
                          label: 'Starts',
                          value: _overtimeTimeLabel(liveData, start),
                          onTap: busy ? null : () => _pickTime(starts: true),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Icon(
                          LucideIcons.arrowRight,
                          size: 14,
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                      Expanded(
                        child: _OvertimeTimeCard(
                          label: 'Ends',
                          value: _overtimeTimeLabel(liveData, end),
                          onTap: busy ? null : () => _pickTime(starts: false),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final hours in const [1, 2, 3, 4]) ...[
                          _OvertimeChip(
                            label: '+${hours}h',
                            enabled: start < 1440,
                            selected: end > start && end - start == hours * 60,
                            onTap: busy || start >= 1440
                                ? null
                                : () => setState(
                                    () => end = math.min(
                                      start + hours * 60,
                                      1440,
                                    ),
                                  ),
                          ),
                          const SizedBox(width: 6),
                        ],
                        _OvertimeChip(
                          label: 'Midnight',
                          enabled: start < 1440,
                          selected: end == 1440,
                          onTap: busy || start >= 1440
                              ? null
                              : () => setState(() => end = 1440),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  _OvertimeWindowBar(
                    start: start,
                    end: end,
                    is12Hour: liveData.prefs['clockFormat'] == '12',
                  ),
                  const SizedBox(height: 6),
                  AnimatedSwitcher(
                    duration: Motion.duration(context, 160),
                    switchInCurve: Motion.curve,
                    switchOutCurve: Motion.curve,
                    child: end > start
                        ? Container(
                            key: const ValueKey('valid'),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: previewOtMs > 0
                                  ? tokens.positiveColor.withValues(
                                      alpha: theme.brightness == Brightness.dark
                                          ? .12
                                          : .07,
                                    )
                                  : colors.surfaceContainerLow,
                              borderRadius: BorderRadius.circular(pillRadius),
                              border: Border.all(
                                color: previewOtMs > 0
                                    ? tokens.positiveColor.withValues(
                                        alpha:
                                            theme.brightness == Brightness.dark
                                            ? .38
                                            : .26,
                                      )
                                    : colors.outlineVariant,
                                width: tokens.borderWidth,
                              ),
                            ),
                            child: Row(
                              children: [
                                Flexible(
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Flexible(
                                        child: Text(
                                          'Window length',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                                color: colors.onSurfaceVariant,
                                              ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      AnimatedSwitcher(
                                        duration: Motion.duration(context, 140),
                                        child: Text(
                                          lengthLabel,
                                          key: ValueKey(lengthLabel),
                                          style: theme.textTheme.labelMedium
                                              ?.copyWith(
                                                fontFamily: 'Geist Mono',
                                                fontFeatures: const [
                                                  FontFeature.tabularFigures(),
                                                ],
                                                fontWeight: FontWeight.w700,
                                              ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Align(
                                    alignment: Alignment.centerRight,
                                    child: Text(
                                      previewText,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(
                                            fontFamily: 'Geist Mono',
                                            fontFeatures: const [
                                              FontFeature.tabularFigures(),
                                            ],
                                            color: previewOtMs > 0
                                                ? tokens.positiveColor
                                                : colors.onSurfaceVariant,
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          )
                        : Container(
                            key: const ValueKey('invalid'),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: colors.error.withValues(alpha: .10),
                              borderRadius: BorderRadius.circular(pillRadius),
                              border: Border.all(
                                color: colors.error.withValues(alpha: .35),
                                width: tokens.borderWidth,
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  LucideIcons.circleAlert,
                                  size: 15,
                                  color: colors.error,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    'Choose an end time after the start.',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: colors.error,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                  ),
                ],
              ),
            },
          ),
        ],
      ),
    );
  }
}
