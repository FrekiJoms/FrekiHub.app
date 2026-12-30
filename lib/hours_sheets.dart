part of 'screens.dart';

String _workDuration(int milliseconds) {
  if (milliseconds > 0 && milliseconds < Duration.millisecondsPerMinute) {
    return '<1m';
  }
  final label = sessionDurationLabel(milliseconds ~/ 1000);
  return label.endsWith('h 00m') ? label.substring(0, label.length - 4) : label;
}

String _batchLabel(String id) => 'Batch #${id.split('-').last}';

class _HoursLink extends StatelessWidget {
  const _HoursLink(this.label, this.icon, this.onPressed);
  final String label;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => TextButton.icon(
    onPressed: withFeedback(onPressed),
    icon: Icon(icon, size: 15),
    label: Text(label),
  );
}

class _HoursRow extends StatelessWidget {
  const _HoursRow(this.label, this.value, {this.onTap});
  final String label, value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap == null ? null : withFeedback(onTap),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: onTap == null ? 34 : 48),
        child: Row(
          children: [
            Expanded(child: Text(label)),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                value,
                textAlign: TextAlign.end,
                style: TextStyle(
                  color: onTap == null
                      ? colors.onSurfaceVariant
                      : colors.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (onTap != null) ...[
              const SizedBox(width: 4),
              Icon(LucideIcons.chevronRight, size: 14, color: colors.primary),
            ],
          ],
        ),
      ),
    );
  }
}

class _HoursTotals extends StatelessWidget {
  const _HoursTotals(this.totals, {this.actual});
  final WorkTotals totals;
  final int? actual;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      _HoursRow('Actual', _workDuration(actual ?? totals.gross)),
      if (totals.net != totals.credited)
        _HoursRow('Net before rounding', _workDuration(totals.net)),
      _HoursRow('Regular', _workDuration(totals.regular)),
      _HoursRow('Overtime', _workDuration(totals.overtime)),
      Divider(height: 1, color: Theme.of(context).colorScheme.outlineVariant),
      _HoursRow('Credited', _workDuration(totals.credited)),
    ],
  );
}

class _OvertimeBatchesSheet extends ConsumerWidget {
  const _OvertimeBatchesSheet(this.initial);
  final AppData initial;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(dataProvider).value ?? initial;
    return PanelContent(
      header: const PanelHeading(title: 'Overtime batches'),
      scrollable: data.work.batches.isNotEmpty,
      child: data.work.batches.isEmpty
          ? const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Text(
                'Select sessions and tap Review hours to create a batch.',
              ),
            )
          : ListView.separated(
              primary: true,
              itemCount: data.work.batches.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final batch = data.work.batches[index];
                return _HoursRow(
                  displayDate(
                    data,
                    DateTime.fromMillisecondsSinceEpoch(batch.created),
                  ),
                  '${_workDuration(data.batchLedger(batch).combined(data.work.members(batch.id, data.sessions)).overtime)} OT · '
                  '${OvertimeStatus.values.byName(batch.status).label}',
                  onTap: () =>
                      panel(context, _OvertimeBatchSheet(data, batch.id)),
                );
              },
            ),
    );
  }
}

class _HoursSelection extends ConsumerStatefulWidget {
  const _HoursSelection(this.initial, this.ids);
  final AppData initial;
  final Set<String> ids;

  @override
  ConsumerState<_HoursSelection> createState() => _HoursSelectionState();
}

class _HoursSelectionState extends ConsumerState<_HoursSelection> {
  bool busy = false;

  Future<void> create() async {
    if (busy) return;
    setState(() => busy = true);
    await guarded(context, () async {
      await ref.read(databaseProvider).createOvertimeBatch(widget.ids);
      if (!mounted) return;
      dataToast(context, 'Overtime batch', DataAction.saved);
      Navigator.pop(context, true);
    });
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(dataProvider).value ?? widget.initial;
    final sessions =
        data.sessions.where((s) => widget.ids.contains(s.id)).toList()
          ..sort((a, b) => a.started.compareTo(b.started));
    final canGroup =
        sessions.length == widget.ids.length &&
        sessions.every(
          (s) =>
              (data.workLedger.bySession[s.id]?.overtime ?? 0) > 0 &&
              data.work.sessions[s.id]?.batchId == null,
        );
    return PanelContent(
      header: const PanelHeading(title: 'Combined hours'),
      footer: canGroup
          ? AppButton(
              label: 'Create overtime batch',
              busy: busy,
              onPressed: create,
            )
          : null,
      child: Column(
        children: [
          _HoursTotals(data.workLedger.combined(sessions)),
          const SizedBox(height: 12),
          for (final s in sessions)
            _HoursRow(
              '${sessionDate(data, s)} · ${clockTime(data, s.started)}',
              WorkLedger.complete(s)
                  ? '${_workDuration(s.ended! - s.started)} actual'
                  : 'Incomplete',
            ),
          if (!canGroup)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'A batch needs completed, ungrouped overtime sessions.',
              ),
            ),
        ],
      ),
    );
  }
}

class _OvertimeBatchSheet extends ConsumerStatefulWidget {
  const _OvertimeBatchSheet(this.initial, this.id);
  final AppData initial;
  final String id;

  @override
  ConsumerState<_OvertimeBatchSheet> createState() =>
      _OvertimeBatchSheetState();
}

class _OvertimeBatchSheetState extends ConsumerState<_OvertimeBatchSheet> {
  bool busy = false;

  void _income(AppData data, WorkTotals totals) => panel(
    context,
    EntryForm(
      data: data,
      day: dayKey(DateTime.now()),
      kind: 'income',
      overtimeBatchId: widget.id,
      overtimeTotal: totals.overtime,
    ),
  );

  Future<void> _setStatus(
    AppData data,
    WorkTotals totals,
    OvertimeStatus status,
  ) async {
    if (busy) return;
    setState(() => busy = true);
    await guarded(context, () async {
      final prompt = await ref
          .read(databaseProvider)
          .setOvertimeBatchStatus(widget.id, status);
      if (!mounted) return;
      dataToast(context, 'Overtime batch', DataAction.updated);
      if (prompt) _income(data, totals);
    });
    if (mounted) setState(() => busy = false);
  }

  Future<void> _dissolve() async {
    if (!await confirm(
          context,
          'Ungroup overtime?',
          'The sessions and their statuses will be kept.',
        ) ||
        !mounted) {
      return;
    }
    setState(() => busy = true);
    await guarded(context, () async {
      await ref.read(databaseProvider).dissolveOvertimeBatch(widget.id);
      if (!mounted) return;
      dataToast(context, 'Overtime batch', DataAction.deleted);
      Navigator.pop(context);
    });
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(dataProvider).value ?? widget.initial;
    final batch = data.batchesById[widget.id];
    if (batch == null) {
      return const PanelContent(child: Text('Batch unavailable.'));
    }
    final members = data.work.members(batch.id, data.sessions).toList()
      ..sort((a, b) => a.started.compareTo(b.started));
    final ledger = data.batchLedger(batch);
    final totals = ledger.combined(members);
    final status = OvertimeStatus.values.byName(batch.status);
    final payment = data.entries
        .where((e) => e.occurrence == WorkHoursBook.paymentKey(batch.id))
        .firstOrNull;
    return PanelContent(
      header: PanelHeading(title: _batchLabel(batch.id)),
      footer: payment != null
          ? AppButton(
              label: 'View income',
              onPressed: () => panel(
                context,
                EntryForm(
                  data: data,
                  day: payment.day,
                  kind: 'income',
                  entry: payment,
                ),
              ),
            )
          : batch.paymentRecorded || status != OvertimeStatus.received
          ? null
          : AppButton(
              label: 'Add as income',
              onPressed: busy ? null : () => _income(data, totals),
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _HoursTotals(totals),
          const SizedBox(height: 8),
          SkeletonValue(
            loading: busy,
            semanticsLabel: 'Updating overtime batch',
            child: selectField(
              'Status',
              status.label,
              OvertimeStatus.values.map((s) => s.label).toList(),
              (value) {
                if (value == status.label) return;
                _setStatus(
                  data,
                  totals,
                  OvertimeStatus.values.firstWhere((s) => s.label == value),
                );
              },
            ),
          ),
          if (batch.paymentRecorded)
            _HoursRow(
              'Income',
              payment == null
                  ? 'Recorded'
                  : money(payment.amount, payment.currency),
            ),
          for (final s in members)
            _HoursRow(
              '${sessionDate(data, s)} · ${clockTime(data, s.started)}',
              '${_workDuration(ledger.bySession[s.id]?.overtime ?? 0)} OT',
            ),
          if (!batch.paymentRecorded)
            AppButton(
              label: 'Ungroup',
              quiet: true,
              onPressed: busy ? null : _dissolve,
            ),
        ],
      ),
    );
  }
}

class _SessionHoursSheet extends ConsumerStatefulWidget {
  const _SessionHoursSheet(this.initial, this.session);
  final AppData initial;
  final Session session;

  @override
  ConsumerState<_SessionHoursSheet> createState() => _SessionHoursSheetState();
}

class _SessionHoursSheetState extends ConsumerState<_SessionHoursSheet> {
  late final saved = widget.initial.work.sessions[widget.session.id];
  late final breakInput = TextEditingController(
    text: saved?.breakMinutes?.toString(),
  );
  late final offset = TextEditingController(
    text: (saved?.adjustmentMinutes ?? 0).toString(),
  );
  late var status = OvertimeStatus.values.byName(saved?.status ?? 'pending');
  bool busy = false;

  @override
  void dispose() {
    breakInput.dispose();
    offset.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (busy) return;
    setState(() => busy = true);
    await guarded(context, () async {
      final breakMinutes = breakInput.text.trim().isEmpty
          ? null
          : _minutes(breakInput, 0, 1440);
      final adjustment = _minutes(offset, -1440, 1440, fallback: 0);
      await ref
          .read(databaseProvider)
          .saveSessionHours(
            widget.session.id,
            breakMinutes,
            adjustment,
            status,
          );
      if (!mounted) return;
      dataToast(context, 'Session hours', DataAction.updated);
      Navigator.pop(context);
    });
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(dataProvider).value ?? widget.initial;
    final s = data.sessions.where((s) => s.id == widget.session.id).firstOrNull;
    final totals = data.hoursFor(widget.session.id);
    if (s == null || totals == null) {
      return const PanelContent(child: Text('Session hours unavailable.'));
    }
    final batch = data.batchesById[data.work.sessions[s.id]?.batchId];
    final policy = batch == null
        ? data.workPolicy
        : WorkPolicy.decode(batch.policy);
    return PanelContent(
      header: const PanelHeading(title: 'Session hours'),
      footer: AppButton(label: 'Save hours', busy: busy, onPressed: save),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _HoursTotals(totals, actual: s.ended! - s.started),
          _HoursRow(
            'Overtime eligibility',
            policy.includes(s.kind) ? 'Eligible' : 'Ineligible',
          ),
          if (totals.overtime > 0 ||
              saved?.status != null && saved!.status != 'pending')
            selectField(
              'Overtime status',
              status.label,
              OvertimeStatus.values.map((s) => s.label).toList(),
              (value) => setState(
                () => status = OvertimeStatus.values.firstWhere(
                  (s) => s.label == value,
                ),
              ),
            ),
          if (batch != null)
            _HoursRow(
              'Overtime batch',
              _batchLabel(batch.id),
              onTap: () => panel(context, _OvertimeBatchSheet(data, batch.id)),
            ),
          const SizedBox(height: 8),
          _MinutesField('Break (min)', breakInput, hint: 'Use policy'),
          const SizedBox(height: 8),
          _MinutesField('Adjustment (± min)', offset, signed: true),
        ],
      ),
    );
  }
}

int _minutes(
  TextEditingController controller,
  int min,
  int max, {
  int? fallback,
}) {
  final input = controller.text.trim();
  if (input.isEmpty && fallback != null) return fallback;
  final value = int.tryParse(input);
  if (value == null || value < min || value > max) {
    throw FormatException('Enter minutes from $min to $max.');
  }
  return value;
}

class _MinutesField extends StatelessWidget {
  const _MinutesField(
    this.label,
    this.controller, {
    this.hint,
    this.signed = false,
  });
  final String label;
  final TextEditingController controller;
  final String? hint;
  final bool signed;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    keyboardType: TextInputType.numberWithOptions(signed: signed),
    inputFormatters: [LengthLimitingTextInputFormatter(5)],
    decoration: InputDecoration(
      labelText: label,
      hintText: hint,
      isDense: true,
    ),
  );
}

class _HoursPolicySheet extends ConsumerStatefulWidget {
  const _HoursPolicySheet(this.data);
  final AppData data;

  @override
  ConsumerState<_HoursPolicySheet> createState() => _HoursPolicySheetState();
}

class _HoursPolicySheetState extends ConsumerState<_HoursPolicySheet> {
  late final policy = widget.data.workPolicy;
  late final standard = TextEditingController(text: policy.standard.toString());
  late final breakInput = TextEditingController(
    text: policy.breakMinutes.toString(),
  );
  late final grace = TextEditingController(text: policy.grace.toString());
  late final threshold = TextEditingController(
    text: policy.threshold.toString(),
  );
  late var cutoff = TimeOfDay(
    hour: policy.cutoff ~/ 60,
    minute: policy.cutoff % 60,
  );
  late var eligibility = policy.eligibility;
  late var basis = policy.basis;
  late var rounding = policy.rounding;
  bool busy = false, advanced = false;

  static const eligibilityLabels = {
    WorkEligibility.workAndOjt: 'Work and OJT',
    WorkEligibility.workOnly: 'Work only',
    WorkEligibility.all: 'All session types',
    WorkEligibility.off: 'Off',
  };
  static const basisLabels = {
    OvertimeBasis.both: 'Cutoff or daily hours',
    OvertimeBasis.cutoff: 'After cutoff',
    OvertimeBasis.daily: 'Over daily hours',
  };

  @override
  void dispose() {
    standard.dispose();
    breakInput.dispose();
    grace.dispose();
    threshold.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (busy) return;
    setState(() => busy = true);
    await guarded(context, () async {
      final next = WorkPolicy(
        standard: _minutes(standard, 1, 1440),
        cutoff: cutoff.hour * 60 + cutoff.minute,
        breakMinutes: _minutes(breakInput, 0, 1440),
        eligibility: eligibility,
        basis: basis,
        grace: _minutes(grace, 0, 1440, fallback: 0),
        threshold: _minutes(threshold, 0, 1440, fallback: 0),
        rounding: rounding,
      );
      await ref.read(databaseProvider).saveWorkPolicy(next);
      if (!mounted) return;
      dataToast(context, 'Working hours policy', DataAction.updated);
      Navigator.pop(context);
    });
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => PanelContent(
    header: const PanelHeading(title: 'Working hours policy'),
    footer: AppButton(label: 'Save policy', busy: busy, onPressed: save),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        selectField(
          'Eligible sessions',
          eligibilityLabels[eligibility]!,
          eligibilityLabels.values.toList(),
          (value) => setState(
            () => eligibility = eligibilityLabels.entries
                .firstWhere((e) => e.value == value)
                .key,
          ),
        ),
        _HoursRow(
          'Regular cutoff',
          cutoff.format(context),
          onTap: () async {
            final time = await showWheelTimePicker(
              context: context,
              initialTime: cutoff,
            );
            if (time != null && mounted) setState(() => cutoff = time);
          },
        ),
        const SizedBox(height: 8),
        _MinutesField('Daily standard (min)', standard),
        const SizedBox(height: 8),
        _MinutesField('Default break (min)', breakInput),
        _HoursLink(
          advanced ? 'Hide overtime rules' : 'Overtime rules',
          advanced ? LucideIcons.chevronUp : LucideIcons.chevronDown,
          () => setState(() => advanced = !advanced),
        ),
        if (advanced) ...[
          selectField(
            'Overtime starts',
            basisLabels[basis]!,
            basisLabels.values.toList(),
            (value) => setState(
              () => basis = basisLabels.entries
                  .firstWhere((e) => e.value == value)
                  .key,
            ),
          ),
          selectField(
            'Rounding',
            rounding == 1 ? 'Exact' : '$rounding min',
            ['Exact', '5 min', '10 min', '15 min', '30 min', '60 min'],
            (value) => setState(
              () => rounding = value == 'Exact'
                  ? 1
                  : int.parse(value.split(' ').first),
            ),
          ),
          const SizedBox(height: 8),
          _MinutesField('Grace period (min)', grace),
          const SizedBox(height: 8),
          _MinutesField('Minimum overtime per day (min)', threshold),
        ],
      ],
    ),
  );
}
