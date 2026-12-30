part of 'screens.dart';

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

String _overtimeTimeLabel(AppData data, int minutes) => minutes == 1440
    ? 'Midnight'
    : DateFormat(data.prefs['clockFormat'] == '12' ? 'h:mm a' : 'HH:mm')
          .format(DateTime.utc(2000, 1, 1, minutes ~/ 60, minutes % 60));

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

class _OvertimeActionPill extends StatelessWidget {
  const _OvertimeActionPill({
    required this.label,
    required this.icon,
    required this.onPressed,
    this.count,
  });

  final String label;
  final IconData icon;
  final VoidCallback onPressed;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final radius = BorderRadius.circular(14);
    return _OvertimePressScale(
      builder: (onHighlightChanged) => Material(
        color: colors.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: colors.outlineVariant.withValues(alpha: .65)),
        ),
        child: InkWell(
          borderRadius: radius,
          onHighlightChanged: onHighlightChanged,
          onTap: withFeedback(onPressed),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 15, color: colors.onSurfaceVariant),
                  const SizedBox(width: 7),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelLarge?.copyWith(fontSize: 13),
                    ),
                  ),
                  if (count != null && count! > 0) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: colors.primary.withValues(alpha: .10),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '$count',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colors.primary,
                          fontWeight: FontWeight.w600,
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
    );
  }
}

class _OvertimeScreen extends ConsumerWidget {
  const _OvertimeScreen(this.initial);
  final AppData initial;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(dataProvider).value ?? initial;
    final dates = data.workPolicy.overtimeDates.values.toList()
      ..sort((a, b) => b.day.compareTo(a.day));
    final totalOtMs = dates.fold<int>(
      0,
      (sum, date) => sum + data.overtimeForDate(date.day),
    );
    final countLabel = dates.isEmpty
        ? 'No dates'
        : dates.length == 1
        ? '1 date'
        : '${dates.length} dates';
    final totalOtLabel = '${_workDuration(totalOtMs)} OT';
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final animDuration = Motion.duration(context, 180);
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
                                style: theme.textTheme.titleLarge,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: MediaQuery.sizeOf(context).width / 2,
                        ),
                        child: AppButton(
                          label: 'Add date',
                          icon: LucideIcons.plus,
                          onPressed: () =>
                              panel(context, _OvertimeDateSheet(data)),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 2, 18, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: AnimatedSwitcher(
                          duration: animDuration,
                          switchInCurve: Motion.curve,
                          switchOutCurve: Motion.curve,
                          layoutBuilder: (current, previous) => Stack(
                            alignment: Alignment.centerLeft,
                            children: [...previous, ?current],
                          ),
                          child: Text(
                            countLabel,
                            key: ValueKey(countLabel),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: AnimatedSwitcher(
                          duration: animDuration,
                          switchInCurve: Motion.curve,
                          switchOutCurve: Motion.curve,
                          layoutBuilder: (current, previous) => Stack(
                            alignment: Alignment.centerRight,
                            children: [...previous, ?current],
                          ),
                          child: Text(
                            totalOtLabel,
                            key: ValueKey(totalOtLabel),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            semanticsLabel:
                                '${_workDuration(totalOtMs)} total dated overtime',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: totalOtMs > 0
                                  ? colors.primary
                                  : colors.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: _OvertimeActionPill(
                          label: 'Batches',
                          icon: LucideIcons.layers,
                          count: data.work.batches.length,
                          onPressed: () =>
                              panel(context, _OvertimeBatchesSheet(data)),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _OvertimeActionPill(
                          label: 'Policy',
                          icon: LucideIcons.slidersHorizontal,
                          onPressed: () =>
                              panel(context, _HoursPolicySheet(data)),
                        ),
                      ),
                    ],
                  ),
                ),
                Divider(
                  height: 1,
                  indent: 16,
                  endIndent: 16,
                  color: colors.outlineVariant.withValues(alpha: .45),
                ),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: Motion.duration(context, 200),
                    switchInCurve: Motion.curve,
                    switchOutCurve: Motion.curve,
                    child: dates.isEmpty
                        ? Center(
                            key: const ValueKey('empty'),
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 52,
                                    height: 52,
                                    decoration: BoxDecoration(
                                      color: colors.surfaceContainerLow,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: colors.outlineVariant.withValues(
                                          alpha: .55,
                                        ),
                                      ),
                                    ),
                                    child: Icon(
                                      LucideIcons.calendarClock,
                                      size: 24,
                                      color: colors.onSurfaceVariant,
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  Text(
                                    'Add a date to set when recorded work counts as overtime.',
                                    textAlign: TextAlign.center,
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: colors.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : ListView.separated(
                            key: const ValueKey('list'),
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                            itemCount: dates.length,
                            separatorBuilder: (_, _) => Divider(
                              height: 1,
                              color: colors.outlineVariant.withValues(
                                alpha: .45,
                              ),
                            ),
                            itemBuilder: (context, index) => _OvertimeDateRow(
                              key: ValueKey(dates[index].day),
                              data: data,
                              date: dates[index],
                              index: index,
                            ),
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
    final earnedMs = data.overtimeForDate(date.day);
    final earned = _workDuration(earnedMs);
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
        builder: (onHighlightChanged) => InkWell(
          borderRadius: BorderRadius.circular(14),
          onHighlightChanged: onHighlightChanged,
          onTap: withFeedback(
            () => panel(context, _OvertimeDateSheet(data, date)),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: hasEarned
                        ? colors.primary.withValues(alpha: .08)
                        : colors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    date.allDay ? LucideIcons.calendarDays : LucideIcons.clock,
                    size: 16,
                    color: hasEarned ? colors.primary : colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _overtimeDayLabel(date.day),
                        style: theme.textTheme.titleSmall,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        window,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                AnimatedContainer(
                  duration: Motion.duration(context, 180),
                  curve: Motion.curve,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: hasEarned
                        ? colors.primary.withValues(alpha: .10)
                        : colors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(999),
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
                        color: hasEarned
                            ? colors.primary
                            : colors.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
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
      color: colors.onSurfaceVariant,
      fontSize: 10.5,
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
        const SizedBox(height: 5),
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
              constraints: const BoxConstraints(minHeight: 40),
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'OVERTIME WINDOW',
          style: TextStyle(
            fontSize: 10,
            letterSpacing: 1.5,
            fontWeight: FontWeight.w600,
            color: colors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: colors.surfaceContainerLow,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: colors.outlineVariant.withValues(alpha: .45),
            ),
          ),
          child: Stack(
            children: [
              Positioned.fill(
                child: AnimatedAlign(
                  duration: duration,
                  curve: Motion.curve,
                  alignment: allDay
                      ? Alignment.centerLeft
                      : Alignment.centerRight,
                  child: FractionallySizedBox(
                    widthFactor: 0.5,
                    heightFactor: 1,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: colors.surface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: colors.outlineVariant.withValues(alpha: .55),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Row(
                children: [
                  segment('All day', true),
                  segment('Time range', false),
                ],
              ),
            ],
          ),
        ),
      ],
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

class _OvertimeDateSheetState extends ConsumerState<_OvertimeDateSheet> {
  late var day = widget.date?.day ?? dayKey(DateTime.now());
  late var allDay = widget.date?.allDay ?? true;
  late var start = widget.date?.startMinute ?? widget.data.workPolicy.cutoff;
  late var end = widget.date?.endMinute ?? math.min(start + 60, 1440);
  bool saving = false, removing = false;
  bool get busy => saving || removing;

  Future<void> _pickDate() async {
    if (busy) return;
    final current = calendarDate(day);
    final chosen = await showWheelDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(math.min(current.year, 2000)),
      lastDate: DateTime(math.max(current.year, 2100), 12, 31),
    );
    if (chosen != null && mounted) setState(() => day = dayKey(chosen));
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
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final validRange = end > start;
    final lengthLabel = validRange
        ? _workDuration((end - start) * Duration.millisecondsPerMinute)
        : '';
    return PanelContent(
      header: PanelHeading(
        title: widget.date == null ? 'Add overtime date' : 'Edit overtime date',
      ),
      footer: AppButton(
        label: 'Save date',
        busy: saving,
        onPressed: busy || !allDay && !validRange ? null : _save,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _HoursRow(
            'Date',
            _overtimeDayLabel(day),
            onTap: busy ? null : _pickDate,
          ),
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
                    padding: const EdgeInsets.fromLTRB(2, 10, 2, 2),
                    child: Text(
                      'Recorded work on this date counts as overtime.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  )
                : Column(
                    key: const ValueKey('timeRange'),
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 4),
                      _HoursRow(
                        'Starts',
                        _overtimeTimeLabel(liveData, start),
                        onTap: busy ? null : () => _pickTime(starts: true),
                      ),
                      _HoursRow(
                        'Ends',
                        _overtimeTimeLabel(liveData, end),
                        onTap: busy ? null : () => _pickTime(starts: false),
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
                            ? ConstrainedBox(
                                key: const ValueKey('valid'),
                                constraints: const BoxConstraints(
                                  minHeight: 34,
                                ),
                                child: Row(
                                  children: [
                                    const Expanded(
                                      child: Text('Window length'),
                                    ),
                                    const SizedBox(width: 8),
                                    AnimatedSwitcher(
                                      duration: Motion.duration(context, 140),
                                      switchInCurve: Motion.curve,
                                      switchOutCurve: Motion.curve,
                                      child: Text(
                                        lengthLabel,
                                        key: ValueKey(lengthLabel),
                                        style: TextStyle(
                                          color: colors.onSurfaceVariant,
                                          fontWeight: FontWeight.w600,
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
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: colors.error.withValues(alpha: .08),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      LucideIcons.circleAlert,
                                      size: 16,
                                      color: colors.error,
                                    ),
                                    const SizedBox(width: 8),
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
          if (widget.date != null) ...[
            const SizedBox(height: 6),
            AppButton(
              label: 'Remove date',
              quiet: true,
              destructive: true,
              busy: removing,
              onPressed: busy ? null : _remove,
            ),
          ],
        ],
      ),
    );
  }
}
