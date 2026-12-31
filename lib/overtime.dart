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
                    Text(
                      label,
                      maxLines: 1,
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: fg,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w600,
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
    final alignment = switch (active) {
      _OvertimeTab.dates => Alignment.centerLeft,
      _OvertimeTab.batches => Alignment.center,
      _OvertimeTab.policy => Alignment.centerRight,
    };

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
      child: Stack(
        children: [
          Positioned.fill(
            child: AnimatedAlign(
              duration: duration,
              curve: Motion.curve,
              alignment: alignment,
              child: FractionallySizedBox(
                widthFactor: 1 / 3,
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(innerRadius),
                    border: Border.all(
                      color: colors.outlineVariant.withValues(
                        alpha: dark ? .95 : 1.0,
                      ),
                      width: tokens.borderWidth,
                    ),
                  ),
                ),
              ),
            ),
          ),
          Row(
            children: [
              tab(_OvertimeTab.dates, 'Dates'),
              tab(_OvertimeTab.batches, 'Batches', badge: batchBadge),
              tab(_OvertimeTab.policy, 'Policy'),
            ],
          ),
        ],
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
  final Set<String> _selectedSessionIds = {};
  final TextEditingController _batchNameController = TextEditingController();
  bool _creatingBatch = false;

  late WorkEligibility _eligibility;
  late int _cutoff;
  late int _standard;
  late int _breakMinutes;
  late OvertimeBasis _basis;
  late int _rounding;
  late int _grace;
  late int _threshold;
  late final TextEditingController _rateController;
  String? _rateCurrency;
  bool _policyDirty = false;
  bool _savingPolicy = false;
  bool _showMorePolicy = false;
  String? _syncedPolicyJson;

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
    _batchNameController.dispose();
    _rateController.dispose();
    super.dispose();
  }

  void _markPolicyDirty(VoidCallback fn) {
    setState(() {
      fn();
      _policyDirty = true;
    });
  }

  Future<void> _createBatch(Set<String> ids) async {
    if (_creatingBatch || ids.isEmpty) return;
    setState(() => _creatingBatch = true);
    await guarded(context, () async {
      await ref
          .read(databaseProvider)
          .createOvertimeBatch(ids, name: _batchNameController.text);
      if (!mounted) return;
      _batchNameController.clear();
      setState(() => _selectedSessionIds.clear());
      dataToast(context, 'Overtime batch', DataAction.saved);
    });
    if (mounted) setState(() => _creatingBatch = false);
  }

  Future<void> _setBatchStatus(
    AppData data,
    OvertimeBatch batch,
    OvertimeStatus status,
  ) async {
    final members = data.work.members(batch.id, data.sessions).toList()
      ..sort((a, b) => a.started.compareTo(b.started));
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
      );
      await ref.read(databaseProvider).saveWorkPolicy(next);
      if (!mounted) return;
      setState(() {
        _rateCurrency = rateMinor > 0 ? rateCurrency : data.currency;
        _syncedPolicyJson = next.encode(dates: data.workPolicy.overtimeDates);
        _policyDirty = false;
      });
      dataToast(context, 'Working hours policy', DataAction.updated);
    });
    if (mounted) setState(() => _savingPolicy = false);
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(dataProvider).value ?? widget.initial;
    final policyJson = data.workPolicy.encode();
    if (!_policyDirty && policyJson != _syncedPolicyJson) {
      _applyPolicy(data.workPolicy, data.currency);
    }
    final dates = data.workPolicy.overtimeDates.values.toList()
      ..sort((a, b) => b.day.compareTo(a.day));
    final totalOtMs = dates.fold<int>(
      0,
      (sum, date) => sum + data.overtimeForDate(date.day),
    );
    final totalOtLabel = '${_workDuration(totalOtMs)} OT';
    final unbatched =
        data.sessions
            .where(
              (s) =>
                  WorkLedger.complete(s) &&
                  (data.workLedger.bySession[s.id]?.overtime ?? 0) > 0 &&
                  data.work.sessions[s.id]?.batchId == null,
            )
            .toList()
          ..sort((a, b) => b.started.compareTo(a.started));
    final unbatchedIds = {for (final s in unbatched) s.id};
    final selectedIds = _selectedSessionIds.intersection(unbatchedIds);
    final selectedOtMs = selectedIds.fold<int>(
      0,
      (sum, id) => sum + (data.workLedger.bySession[id]?.overtime ?? 0),
    );
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tokens = Design.styleOf(context);
    final pillRadius = (tokens.controlRadius - 2).clamp(4.0, 20.0);
    final badgeCount = unbatched.isNotEmpty
        ? unbatched.length
        : data.work.batches.length;

    Widget? bottomAction = switch (_tab) {
      _OvertimeTab.dates => AppButton(
        label: 'Add date',
        icon: LucideIcons.plus,
        onPressed: () => panel(context, _OvertimeDateSheet(data)),
      ),
      _OvertimeTab.batches =>
        selectedIds.isNotEmpty
            ? AppButton(
                label:
                    'Create batch (${selectedIds.length}) · ${_workDuration(selectedOtMs)} OT',
                busy: _creatingBatch,
                onPressed: () => _createBatch(selectedIds),
              )
            : unbatched.isNotEmpty
            ? AppButton(
                label: 'Select all ready (${unbatched.length})',
                secondary: true,
                onPressed: () =>
                    setState(() => _selectedSessionIds.addAll(unbatchedIds)),
              )
            : null,
      _OvertimeTab.policy => AppButton(
        label: 'Save policy',
        busy: _savingPolicy,
        onPressed: _savingPolicy ? null : () => _savePolicy(data),
      ),
    };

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
                        tooltip: 'Back to Sessions',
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
                      AnimatedContainer(
                        duration: Motion.duration(context, 180),
                        curve: Motion.curve,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: totalOtMs > 0
                              ? tokens.positiveColor.withValues(
                                  alpha: theme.brightness == Brightness.dark
                                      ? .16
                                      : .10,
                                )
                              : colors.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(pillRadius),
                          border: Border.all(
                            color: totalOtMs > 0
                                ? tokens.positiveColor.withValues(
                                    alpha: theme.brightness == Brightness.dark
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
                            totalOtLabel,
                            key: ValueKey(totalOtLabel),
                            semanticsLabel:
                                '${_workDuration(totalOtMs)} total dated overtime',
                            style: theme.textTheme.labelMedium?.copyWith(
                              fontFamily: 'Geist Mono',
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                              color: totalOtMs > 0
                                  ? tokens.positiveColor
                                  : colors.onSurfaceVariant,
                              fontWeight: FontWeight.w700,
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
                    batchBadge: badgeCount,
                    onChanged: (next) {
                      if (_tab != next) setState(() => _tab = next);
                    },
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
                    child: switch (_tab) {
                      _OvertimeTab.dates => _OvertimeDatesTab(
                        key: const ValueKey('dates'),
                        data: data,
                        dates: dates,
                        unbatchedCount: unbatched.length,
                        onOpenBatches: () =>
                            setState(() => _tab = _OvertimeTab.batches),
                      ),
                      _OvertimeTab.batches => _OvertimeBatchesTab(
                        key: const ValueKey('batches'),
                        data: data,
                        unbatched: unbatched,
                        selectedIds: selectedIds,
                        nameController: _batchNameController,
                        onToggleSession: (id) => setState(() {
                          if (!_selectedSessionIds.remove(id)) {
                            _selectedSessionIds.add(id);
                          }
                        }),
                        onSelectAll: () => setState(() {
                          if (selectedIds.length == unbatched.length) {
                            _selectedSessionIds.clear();
                          } else {
                            _selectedSessionIds.addAll(unbatchedIds);
                          }
                        }),
                        onStatusChanged: (batch, status) =>
                            _setBatchStatus(data, batch, status),
                      ),
                      _OvertimeTab.policy => _OvertimePolicyTab(
                        key: const ValueKey('policy'),
                        data: data,
                        rateCurrency:
                            _rateCurrency ??
                            data.workPolicy.hourlyRateCurrency ??
                            data.currency,
                        eligibility: _eligibility,
                        cutoff: _cutoff,
                        standard: _standard,
                        breakMinutes: _breakMinutes,
                        basis: _basis,
                        rounding: _rounding,
                        grace: _grace,
                        threshold: _threshold,
                        rateController: _rateController,
                        showMore: _showMorePolicy,
                        onToggleMore: () =>
                            setState(() => _showMorePolicy = !_showMorePolicy),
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
                  child: bottomAction == null
                      ? const SizedBox.shrink(key: ValueKey('emptyDock'))
                      : Container(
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
        ],
      ),
    );
  }
}

class _OvertimeDatesTab extends StatelessWidget {
  const _OvertimeDatesTab({
    super.key,
    required this.data,
    required this.dates,
    required this.unbatchedCount,
    required this.onOpenBatches,
  });

  final AppData data;
  final List<OvertimeDate> dates;
  final int unbatchedCount;
  final VoidCallback onOpenBatches;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final tokens = Design.styleOf(context);
    final chipRadius = (tokens.controlRadius - 4).clamp(4.0, 16.0);
    final countLabel = dates.isEmpty
        ? 'No dates'
        : dates.length == 1
        ? '1 date'
        : '${dates.length} dates';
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
          child: dates.isEmpty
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
                            'Add dates where recorded work counts as overtime.',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                  itemCount: dates.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) => _OvertimeDateRow(
                    key: ValueKey(dates[index].day),
                    data: data,
                    date: dates[index],
                    index: index,
                  ),
                ),
        ),
      ],
    );
  }
}

class _OvertimeDateRow extends StatelessWidget {
  const _OvertimeDateRow({
    super.key,
    required this.data,
    required this.date,
    required this.index,
  });

  final AppData data;
  final OvertimeDate date;
  final int index;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final tokens = Design.styleOf(context);
    final iconRadius = (tokens.controlRadius - 1).clamp(4.0, 16.0);
    final badgeRadius = (tokens.controlRadius - 3).clamp(4.0, 16.0);
    final earnedMs = data.overtimeForDate(date.day);
    final earned = _workDuration(earnedMs);
    final hasRecordedWork =
        (data.workLedger.byDay[date.day]?.gross ?? 0) > 0 || earnedMs > 0;
    final window = date.allDay
        ? 'All day · Based on worked hours'
        : '${_overtimeTimeLabel(data, date.startMinute!)}–${_overtimeTimeLabel(data, date.endMinute!)}'
              ' · ${_workDuration((date.endMinute! - date.startMinute!) * Duration.millisecondsPerMinute)} window';
    final entranceMs = 200 + math.min(index, 6) * 35;
    final hasEarned = earnedMs > 0;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Motion.duration(context, entranceMs),
      curve: Motion.curve,
      builder: (context, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, (1 - value) * 6),
          child: child,
        ),
      ),
      child: _OvertimePressScale(
        builder: (onHighlightChanged) => Material(
          color: colors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(tokens.cardRadius),
            side: BorderSide(
              color: hasEarned
                  ? tokens.positiveColor.withValues(alpha: dark ? .38 : .28)
                  : colors.outlineVariant,
              width: tokens.borderWidth,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            borderRadius: BorderRadius.circular(tokens.cardRadius),
            onHighlightChanged: onHighlightChanged,
            onTap: withFeedback(
              () => panel(context, _OvertimeDateSheet(data, date)),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: hasEarned
                          ? tokens.positiveColor.withValues(
                              alpha: dark ? .16 : .10,
                            )
                          : colors.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(iconRadius),
                      border: Border.all(
                        color: hasEarned
                            ? tokens.positiveColor.withValues(
                                alpha: dark ? .35 : .24,
                              )
                            : colors.outlineVariant,
                        width: tokens.borderWidth,
                      ),
                    ),
                    child: Icon(
                      date.allDay
                          ? LucideIcons.calendarDays
                          : LucideIcons.clock,
                      size: 16,
                      color: hasEarned
                          ? tokens.positiveColor
                          : colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _overtimeDayLabel(date.day),
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            letterSpacing: -.2,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          window,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontFeatures: const [FontFeature.tabularFigures()],
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                        if (!hasRecordedWork) ...[
                          const SizedBox(height: 3),
                          Text(
                            'No recorded work',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colors.onSurfaceVariant.withValues(
                                alpha: .75,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  AnimatedContainer(
                    duration: Motion.duration(context, 180),
                    curve: Motion.curve,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: hasEarned
                          ? tokens.positiveColor.withValues(
                              alpha: dark ? .16 : .10,
                            )
                          : colors.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(badgeRadius),
                      border: Border.all(
                        color: hasEarned
                            ? tokens.positiveColor.withValues(
                                alpha: dark ? .38 : .26,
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
                        '$earned OT',
                        key: ValueKey(earned),
                        semanticsLabel: '$earned overtime earned',
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontFamily: 'Geist Mono',
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: hasEarned
                              ? tokens.positiveColor
                              : colors.onSurfaceVariant,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    LucideIcons.chevronRight,
                    size: 14,
                    color: colors.onSurfaceVariant,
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

class _OvertimeBatchesTab extends StatelessWidget {
  const _OvertimeBatchesTab({
    super.key,
    required this.data,
    required this.unbatched,
    required this.selectedIds,
    required this.nameController,
    required this.onToggleSession,
    required this.onSelectAll,
    required this.onStatusChanged,
  });

  final AppData data;
  final List<Session> unbatched;
  final Set<String> selectedIds;
  final TextEditingController nameController;
  final ValueChanged<String> onToggleSession;
  final VoidCallback onSelectAll;
  final void Function(OvertimeBatch batch, OvertimeStatus status)
  onStatusChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final tokens = Design.styleOf(context);
    final chipRadius = (tokens.controlRadius - 4).clamp(4.0, 16.0);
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
                  'Completed overtime sessions appear here so you can group them into a batch and record Finance income.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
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
    return KeyboardFocusRevealer(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (unbatched.isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(tokens.cardRadius),
                  border: Border.all(
                    color: selectedIds.isNotEmpty
                        ? colors.primary.withValues(alpha: dark ? .45 : .35)
                        : colors.outlineVariant,
                    width: tokens.borderWidth,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text('READY TO BATCH', style: sectionStyle),
                        ),
                        Material(
                          color: colors.surfaceContainerLow,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(chipRadius),
                            side: BorderSide(
                              color: colors.outlineVariant,
                              width: tokens.borderWidth,
                            ),
                          ),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(chipRadius),
                            onTap: withFeedback(onSelectAll),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              child: Text(
                                selectedIds.length == unbatched.length
                                    ? 'Clear'
                                    : 'Select all',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: colors.primary,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (selectedIds.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      TextField(
                        controller: nameController,
                        maxLength: 60,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(
                          labelText: 'Batch name (optional)',
                          hintText: 'e.g. December OT',
                          isDense: true,
                          counterText: '',
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    for (var i = 0; i < unbatched.length; i++) ...[
                      () {
                        final s = unbatched[i];
                        final selected = selectedIds.contains(s.id);
                        final otMs =
                            data.workLedger.bySession[s.id]?.overtime ?? 0;
                        final est = policy.estimatedPay(otMs);
                        return _OvertimePressScale(
                          builder: (onHighlightChanged) => InkWell(
                            borderRadius: BorderRadius.circular(
                              tokens.controlRadius,
                            ),
                            onHighlightChanged: onHighlightChanged,
                            onTap: withFeedback(() => onToggleSession(s.id)),
                            child: AnimatedContainer(
                              duration: Motion.duration(context, 160),
                              curve: Motion.curve,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 9,
                              ),
                              decoration: BoxDecoration(
                                color: selected
                                    ? colors.primary.withValues(
                                        alpha: dark ? .12 : .07,
                                      )
                                    : colors.surfaceContainerLow,
                                borderRadius: BorderRadius.circular(
                                  tokens.controlRadius,
                                ),
                                border: Border.all(
                                  color: selected
                                      ? colors.primary.withValues(
                                          alpha: dark ? .55 : .45,
                                        )
                                      : colors.outlineVariant,
                                  width: tokens.borderWidth,
                                ),
                              ),
                              child: Row(
                                children: [
                                  AnimatedContainer(
                                    duration: Motion.duration(context, 160),
                                    curve: Motion.curve,
                                    width: 21,
                                    height: 21,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: selected
                                          ? colors.primary
                                          : Colors.transparent,
                                      border: Border.all(
                                        width: 1.5,
                                        color: selected
                                            ? colors.primary
                                            : colors.outline,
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
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          DateFormat('EEE, d MMM')
                                              .format(calendarDate(s.day)),
                                          style: theme.textTheme.titleSmall
                                              ?.copyWith(
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w700,
                                              ),
                                        ),
                                        const SizedBox(height: 1),
                                        Text(
                                          '${clockTime(data, s.started)}–${clockTime(data, s.ended!)} · ${s.kind}',
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                                fontFamily: 'Geist Mono',
                                                fontFeatures: const [
                                                  FontFeature.tabularFigures(),
                                                ],
                                                color: colors.onSurfaceVariant,
                                                fontSize: 11.5,
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: tokens.positiveColor
                                              .withValues(
                                                alpha: dark ? .16 : .10,
                                              ),
                                          borderRadius: BorderRadius.circular(
                                            chipRadius,
                                          ),
                                          border: Border.all(
                                            color: tokens.positiveColor
                                                .withValues(
                                                  alpha: dark ? .38 : .26,
                                                ),
                                            width: tokens.borderWidth,
                                          ),
                                        ),
                                        child: Text(
                                          '+${_workDuration(otMs)} OT',
                                          style: theme.textTheme.labelSmall
                                              ?.copyWith(
                                                fontFamily: 'Geist Mono',
                                                fontFeatures: const [
                                                  FontFeature.tabularFigures(),
                                                ],
                                                color: tokens.positiveColor,
                                                fontWeight: FontWeight.w700,
                                              ),
                                        ),
                                      ),
                                      if (est > 0) ...[
                                        const SizedBox(height: 2),
                                        Text(
                                          money(est, rateCurrency),
                                          style: theme.textTheme.labelSmall
                                              ?.copyWith(
                                                fontFamily: 'Geist Mono',
                                                fontFeatures: const [
                                                  FontFeature.tabularFigures(),
                                                ],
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
                        );
                      }(),
                      if (i < unbatched.length - 1) const SizedBox(height: 7),
                    ],
                  ],
                ),
              ),
              if (batches.isNotEmpty) const SizedBox(height: 16),
            ],
            if (batches.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.only(bottom: 8, left: 2),
                child: Text('SAVED BATCHES', style: sectionStyle),
              ),
              for (final batch in batches) ...[
                _OvertimeBatchCard(
                  data: data,
                  batch: batch,
                  onStatusChanged: (status) => onStatusChanged(batch, status),
                ),
                const SizedBox(height: 10),
              ],
            ],
            const KeyboardScrollSpacer(),
          ],
        ),
      ),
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
      ..sort((a, b) => a.started.compareTo(b.started));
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
                      button: true,
                      label: 'Change batch status, currently ${palette.label}',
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
                          onTap: withFeedback(() async {
                            final next = await showChoiceMenu<OvertimeStatus>(
                              anchor,
                              choices: {
                                for (final option in OvertimeStatus.values)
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
                                const SizedBox(width: 3),
                                Icon(
                                  LucideIcons.chevronDown,
                                  size: 11,
                                  color: palette.accent,
                                ),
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
                  'Est. ${money(rawEstimated, rateCurrency)} · ${money(batchPolicy.hourlyRate, rateCurrency)}/hr',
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

class _OvertimePolicyTab extends StatelessWidget {
  const _OvertimePolicyTab({
    super.key,
    required this.data,
    required this.rateCurrency,
    required this.eligibility,
    required this.cutoff,
    required this.standard,
    required this.breakMinutes,
    required this.basis,
    required this.rounding,
    required this.grace,
    required this.threshold,
    required this.rateController,
    required this.showMore,
    required this.onToggleMore,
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
  final WorkEligibility eligibility;
  final int cutoff, standard, breakMinutes, rounding, grace, threshold;
  final OvertimeBasis basis;
  final TextEditingController rateController;
  final bool showMore;
  final VoidCallback onToggleMore, onRateChanged, onClearRate;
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
          Text(
            value,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              fontFamily: 'Geist Mono',
              fontFeatures: const [FontFeature.tabularFigures()],
              fontWeight: FontWeight.w700,
              color: colors.onSurface,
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
    if (rawRate.isNotEmpty) {
      try {
        parsedRate = parseMoney(rawRate, rateCurrency);
      } catch (_) {}
    }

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
              ],
            ),
            const SizedBox(height: 10),
            _policyCard(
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
              ],
            ),
            const SizedBox(height: 10),
            _policyCard(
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
              ],
            ),
            const SizedBox(height: 10),
            _policyCard(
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
            const SizedBox(height: 10),
            _policyCard(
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
                              padding: const EdgeInsets.symmetric(vertical: 10),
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
                              padding: const EdgeInsets.symmetric(vertical: 12),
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
                                for (final mins in const [1, 5, 10, 15, 30, 60])
                                  _OvertimeChip(
                                    label: mins == 1 ? 'Exact' : '${mins}m',
                                    selected: rounding == mins,
                                    onTap: () => onRoundingChanged(mins),
                                  ),
                              ],
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 12),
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
                              padding: const EdgeInsets.symmetric(vertical: 12),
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
            const KeyboardScrollSpacer(),
          ],
        ),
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
  const _OvertimeModeToggle({required this.allDay, required this.onChanged});

  final bool allDay;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tokens = Design.styleOf(context);
    final innerRadius = (tokens.controlRadius - 3).clamp(4.0, 20.0);
    final duration = Motion.duration(context, 180);
    Widget segment(String label, bool value) {
      final selected = allDay == value;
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
                  padding: const EdgeInsets.symmetric(horizontal: 6),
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
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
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
      child: Stack(
        children: [
          Positioned.fill(
            child: AnimatedAlign(
              duration: duration,
              curve: Motion.curve,
              alignment: allDay ? Alignment.centerLeft : Alignment.centerRight,
              child: FractionallySizedBox(
                widthFactor: 0.5,
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(innerRadius),
                    border: Border.all(
                      color: colors.outlineVariant,
                      width: tokens.borderWidth,
                    ),
                  ),
                ),
              ),
            ),
          ),
          Row(
            children: [segment('All day', true), segment('Time range', false)],
          ),
        ],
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
  const _OvertimeDateSheet(this.data, [this.date]);
  final AppData data;
  final OvertimeDate? date;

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
      _recordedDateOptions(widget.data).firstOrNull?.day ??
      _firstAvailableDay(widget.data);
  late var allDay = widget.date?.allDay ?? true;
  late var start = widget.date?.startMinute ?? widget.data.workPolicy.cutoff;
  late var end = widget.date?.endMinute ?? math.min(start + 60, 1440);
  bool saving = false, removing = false;
  bool get busy => saving || removing;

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
    if (chosenDay != widget.date?.day &&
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
    if (busy || !allDay && end <= start) return;
    setState(() => saving = true);
    await guarded(context, () async {
      final saved = OvertimeDate(
        day,
        startMinute: allDay ? null : start,
        endMinute: allDay ? null : end,
      );
      await ref
          .read(databaseProvider)
          .saveOvertimeDate(saved, previousDay: widget.date?.day);
      if (!mounted) return;
      dataToast(
        context,
        'Overtime date',
        widget.date == null ? DataAction.saved : DataAction.updated,
      );
      Navigator.pop(context);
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
      Navigator.pop(context);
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
    final validRange = end > start;
    final lengthLabel = validRange
        ? _workDuration((end - start) * Duration.millisecondsPerMinute)
        : '';
    final previewOtMs = selectedOption.count > 0 && (allDay || validRange)
        ? _previewOvertimeForDate(
            liveData,
            OvertimeDate(
              day,
              startMinute: allDay ? null : start,
              endMinute: allDay ? null : end,
            ),
          )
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

    final alreadyConfigured =
        widget.date?.day != day &&
        liveData.workPolicy.overtimeDates.containsKey(day);
    final saveButton = AppButton(
      label: 'Save date',
      busy: saving,
      onPressed: busy || alreadyConfigured || !allDay && !validRange
          ? null
          : _save,
    );

    return PanelContent(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      header: PanelHeading(
        title: widget.date == null ? 'Add overtime date' : 'Edit overtime date',
      ),
      footer: widget.date == null
          ? saveButton
          : PanelActions(
              children: [
                saveButton,
                AppButton(
                  label: 'Remove date',
                  quiet: true,
                  destructive: true,
                  busy: removing,
                  onPressed: busy ? null : _remove,
                ),
              ],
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
              allDay: allDay,
              onChanged: (value) {
                if (!busy && allDay != value) {
                  setState(() => allDay = value);
                }
              },
            ),
          ),
          AnimatedSwitcher(
            duration: Motion.duration(context, 180),
            switchInCurve: Motion.curve,
            switchOutCurve: Motion.curve,
            layoutBuilder: (current, previous) => Stack(
              alignment: Alignment.topCenter,
              children: [...previous, ?current],
            ),
            child: allDay
                ? Padding(
                    key: const ValueKey('allDay'),
                    padding: const EdgeInsets.only(top: 8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: previewOtMs > 0
                            ? tokens.positiveColor.withValues(
                                alpha: theme.brightness == Brightness.dark
                                    ? .12
                                    : .07,
                              )
                            : colors.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(
                          tokens.controlRadius,
                        ),
                        border: Border.all(
                          color: previewOtMs > 0
                              ? tokens.positiveColor.withValues(
                                  alpha: theme.brightness == Brightness.dark
                                      ? .38
                                      : .28,
                                )
                              : colors.outlineVariant,
                          width: tokens.borderWidth,
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Recorded work counts as overtime.',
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
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                              color: previewOtMs > 0
                                  ? tokens.positiveColor
                                  : colors.onSurfaceVariant,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : Column(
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
                              onTap: busy
                                  ? null
                                  : () => _pickTime(starts: true),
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
                              onTap: busy
                                  ? null
                                  : () => _pickTime(starts: false),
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
                                selected:
                                    validRange && end - start == hours * 60,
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
                        child: validRange
                            ? Container(
                                key: const ValueKey('valid'),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  color: previewOtMs > 0
                                      ? tokens.positiveColor.withValues(
                                          alpha:
                                              theme.brightness ==
                                                  Brightness.dark
                                              ? .12
                                              : .07,
                                        )
                                      : colors.surfaceContainerLow,
                                  borderRadius: BorderRadius.circular(
                                    pillRadius,
                                  ),
                                  border: Border.all(
                                    color: previewOtMs > 0
                                        ? tokens.positiveColor.withValues(
                                            alpha:
                                                theme.brightness ==
                                                    Brightness.dark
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
                                                    color:
                                                        colors.onSurfaceVariant,
                                                  ),
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          AnimatedSwitcher(
                                            duration: Motion.duration(
                                              context,
                                              140,
                                            ),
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
                                  borderRadius: BorderRadius.circular(
                                    pillRadius,
                                  ),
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
                                        style: theme.textTheme.bodySmall
                                            ?.copyWith(color: colors.error),
                                      ),
                                    ),
                                  ],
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
