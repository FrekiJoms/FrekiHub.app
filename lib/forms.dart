part of 'screens.dart';

class SessionForm extends ConsumerStatefulWidget {
  final AppData data;
  final Session? session;
  final String day;
  const SessionForm({
    super.key,
    required this.data,
    required this.day,
    this.session,
  });
  @override
  ConsumerState<SessionForm> createState() => _SessionFormState();
}

class _SessionFormState extends ConsumerState<SessionForm> {
  late DateTime day, start;
  DateTime? end;
  late String kind;
  late TextEditingController note;
  bool saving = false;
  @override
  void initState() {
    super.initState();
    day = calendarDate(widget.day);
    start = widget.session == null
        ? DateTime(day.year, day.month, day.day, 8)
        : DateTime.fromMillisecondsSinceEpoch(widget.session!.started);
    end = widget.session == null
        ? DateTime(day.year, day.month, day.day, 17)
        : widget.session!.ended == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(widget.session!.ended!);
    kind = widget.session?.kind ?? 'OJT';
    note = TextEditingController(text: widget.session?.note ?? '');
  }

  @override
  void dispose() {
    note.dispose();
    super.dispose();
  }

  Future<void> time(bool ending) async {
    final old = ending ? end ?? start : start;
    final date = await showWheelDatePicker(
      context: context,
      initialDate: old,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (date == null || !mounted) {
      return;
    }
    final t = await showWheelTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(old),
    );
    if (t != null && mounted) {
      setState(() {
        final value = DateTime(
          date.year,
          date.month,
          date.day,
          t.hour,
          t.minute,
        );
        if (ending) {
          end = value;
        } else {
          start = value;
          day = date;
        }
      });
    }
  }

  Future<void> save() async {
    if (end != null && !end!.isAfter(start)) {
      toast(context, 'Clock out must be later than clock in.', error: true);
      return;
    }
    if (end == null && start.isAfter(DateTime.now())) {
      toast(
        context,
        'A running session cannot start in the future.',
        error: true,
      );
      return;
    }
    setState(() {
      saving = true;
    });
    try {
      final db = ref.read(databaseProvider);
      await saveWithLocation(
        context,
        db,
        () => db
            .into(db.sessions)
            .insertOnConflictUpdate(
              Session(
                id: widget.session?.id ?? newId(),
                day: dayKey(day),
                kind: kind,
                started: start.millisecondsSinceEpoch,
                ended: end?.millisecondsSinceEpoch,
                note: note.text.trim(),
              ),
            ),
      );
      if (mounted) {
        dataToast(
          context,
          'Session',
          widget.session == null ? DataAction.saved : DataAction.updated,
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          saving = false;
        });
        toast(
          context,
          'Could not save session. Check that no other session is running, then try again.',
          error: true,
        );
      }
    }
  }

  @override
  Widget build(BuildContext c) {
    final colors = Theme.of(c).colorScheme;
    final dark = Theme.of(c).brightness == Brightness.dark;
    final tokens = Design.styleOf(c);
    return PanelContent(
      header: PanelHeading(
        title: widget.session == null ? 'Add a session' : 'Session details',
      ),
      footer: PanelActions(
        leading: widget.session != null
            ? AppIconAction(
                icon: LucideIcons.trash2,
                tooltip: 'Delete session',
                destructive: true,
                onPressed: saving
                    ? null
                    : () async {
                        final deleted = await deleteSession(
                          c,
                          ref,
                          widget.session!,
                        );
                        if (deleted && c.mounted) {
                          Navigator.pop(c);
                        }
                      },
              )
            : null,
        children: [
          AppButton(label: 'Save session', busy: saving, onPressed: save),
          AppButton(
            label: 'Cancel',
            quiet: true,
            onPressed: () => Navigator.pop(c),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          spaced(
            selectField('Session type', kind, [
              'OJT',
              'Work',
              'Study',
              'Personal',
            ], (v) => setState(() => kind = v)),
          ),
          spaced(
            Row(
              children: [
                Expanded(
                  child: _FormPickerButton(
                    compact: true,
                    icon: LucideIcons.logIn,
                    label: 'Clock in',
                    text:
                        '${displayDate(widget.data, start)}\n${clockTime(widget.data, start.millisecondsSinceEpoch)}',
                    accent: colors.primary,
                    onTap: () => time(false),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _FormPickerButton(
                    compact: true,
                    icon: LucideIcons.logOut,
                    label: 'Clock out',
                    text: end == null
                        ? 'Still running'
                        : '${displayDate(widget.data, end!)}\n${clockTime(widget.data, end!.millisecondsSinceEpoch)}',
                    accent: end == null ? colors.primary : null,
                    onTap: () => time(true),
                  ),
                ),
              ],
            ),
          ),
          if (widget.session?.ended == null && widget.session != null)
            spaced(
              Material(
                color: colors.primaryContainer,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(tokens.controlRadius),
                  side: BorderSide(
                    width: tokens.borderWidth,
                    color: colors.primary.withValues(alpha: dark ? .42 : .28),
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: withFeedback(
                    () => setState(() => end = DateTime.now()),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          LucideIcons.circleCheck,
                          size: 16,
                          color: colors.primary,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'End now',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: colors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          if (widget.session case final Session recorded
              when WorkLedger.complete(recorded))
            spaced(
              _HoursRow(
                'Work hours',
                _workDuration(widget.data.hoursFor(recorded.id)?.credited ?? 0),
                onTap: () =>
                    panel(c, _SessionHoursSheet(widget.data, recorded)),
              ),
            ),
          spaced(
            TextField(
              controller: note,
              decoration: const InputDecoration(labelText: 'Session note'),
              minLines: 2,
              maxLines: 4,
            ),
          ),
        ],
      ),
    );
  }
}

class EntryForm extends ConsumerStatefulWidget {
  final AppData data;
  final String day, kind;
  final Entry? entry;
  final String? overtimeBatchId;
  final int? overtimeTotal;
  final int? overtimeEstimatedAmount;
  const EntryForm({
    super.key,
    required this.data,
    required this.day,
    required this.kind,
    this.entry,
    this.overtimeBatchId,
    this.overtimeTotal,
    this.overtimeEstimatedAmount,
  });
  @override
  ConsumerState<EntryForm> createState() => _EntryFormState();
}

class _EntryFormState extends ConsumerState<EntryForm> {
  late String category, method, kind, day, _initialDay;
  late TextEditingController amount, note;
  TimeOfDay? executedTime;
  int? _initialRecordedAt;
  bool _timeEdited = false;
  bool busy = false;
  bool get overtimePayment => widget.overtimeBatchId != null;
  bool get linkedPayment =>
      widget.entry?.occurrence?.startsWith('overtime:') ?? false;
  @override
  void initState() {
    super.initState();
    final e = widget.entry;
    kind = e?.kind ?? widget.kind;
    day = e?.day ?? widget.day;
    _initialDay = day;
    _initialRecordedAt = e?.recordedAt;
    executedTime = e == null
        ? TimeOfDay.now()
        : e.recordedAt == null
        ? null
        : TimeOfDay.fromDateTime(
            DateTime.fromMillisecondsSinceEpoch(e.recordedAt!),
          );
    category =
        e?.category ??
        (kind == 'income'
            ? 'Salary'
            : kind == 'savings'
            ? 'Savings'
            : widget.data.categories.first);
    method = e?.method ?? widget.data.methods.first;
    amount = TextEditingController(
      text: e != null
          ? editableMoney(e.amount, e.currency)
          : overtimePayment &&
                widget.overtimeEstimatedAmount != null &&
                widget.overtimeEstimatedAmount! > 0
          ? editableMoney(widget.overtimeEstimatedAmount!, widget.data.currency)
          : '',
    );
    note = TextEditingController(
      text: e?.note ?? (overtimePayment ? 'OT PAY' : ''),
    );
  }

  @override
  void dispose() {
    amount.dispose();
    note.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (busy) return;
    try {
      final currency = widget.entry?.currency ?? widget.data.currency;
      final minor = parseMoney(amount.text, currency);
      if (minor <= 0) {
        throw const FormatException('Amount must be greater than zero.');
      }
      setState(() {
        busy = true;
      });
      final db = ref.read(databaseProvider);
      final int? recordedAt;
      if (widget.entry != null && !_timeEdited && day == _initialDay) {
        recordedAt = _initialRecordedAt;
      } else if (executedTime == null) {
        recordedAt = null;
      } else if (widget.entry == null &&
          !_timeEdited &&
          day == dayKey(DateTime.now())) {
        recordedAt = DateTime.now().millisecondsSinceEpoch;
      } else {
        final date = calendarDate(day);
        recordedAt = DateTime(
          date.year,
          date.month,
          date.day,
          executedTime!.hour,
          executedTime!.minute,
        ).millisecondsSinceEpoch;
      }
      final entry = Entry(
        id: widget.entry?.id ?? newId(),
        day: day,
        kind: kind,
        amount: minor,
        currency: currency,
        category: category,
        method: method,
        note: note.text.trim(),
        occurrence: widget.entry?.occurrence,
        recordedAt: recordedAt,
      );
      await saveWithLocation(
        context,
        db,
        () => overtimePayment
            ? db.recordOvertimeIncome(widget.overtimeBatchId!, entry)
            : db.into(db.entries).insertOnConflictUpdate(entry),
      );
      if (mounted) {
        dataToast(
          context,
          'Transaction',
          widget.entry == null ? DataAction.saved : DataAction.updated,
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        busy = false;
      });
      toast(
        context,
        e is FormatException
            ? e.message
            : e is StateError && overtimePayment
            ? e.message.toString()
            : 'Unable to save transaction. Try again.',
        error: true,
      );
    }
  }

  @override
  Widget build(BuildContext c) => PanelContent(
    header: PanelHeading(
      title: overtimePayment
          ? 'Overtime compensation'
          : widget.entry == null
          ? 'Add $kind'
          : 'Edit transaction',
    ),
    footer: PanelActions(
      leading: widget.entry != null
          ? AppIconAction(
              icon: LucideIcons.trash2,
              tooltip: 'Delete transaction',
              destructive: true,
              onPressed: busy
                  ? null
                  : () async {
                      if (await confirm(
                        c,
                        'Delete transaction?',
                        'This record will be permanently removed.',
                      )) {
                        if (!c.mounted) return;
                        await guarded(c, () async {
                          final db = ref.read(databaseProvider);
                          await (db.delete(
                            db.entries,
                          )..where((e) => e.id.equals(widget.entry!.id))).go();
                          if (c.mounted) {
                            dataToast(c, 'Transaction', DataAction.deleted);
                            Navigator.pop(c);
                          }
                        });
                      }
                    },
            )
          : null,
      children: [
        AppButton(
          label: overtimePayment ? 'Add as income' : 'Save transaction',
          busy: busy,
          onPressed: save,
        ),
        AppButton(
          label: overtimePayment ? 'Dismiss' : 'Cancel',
          quiet: true,
          onPressed: () => Navigator.pop(c),
        ),
      ],
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (overtimePayment)
          spaced(
            _HoursRow(
              widget.data.batchName(widget.overtimeBatchId!),
              '${_workDuration(widget.overtimeTotal!)} OT',
            ),
          )
        else if (linkedPayment)
          spaced(
            _HoursRow(
              'Overtime income',
              widget.data.batchName(
                widget.entry!.occurrence!.substring('overtime:'.length),
              ),
            ),
          )
        else
          spaced(
            _KindSegmentedControl(
              value: kind,
              onChanged: (v) {
                setState(() {
                  final previousDefault = kind == 'income'
                      ? 'Salary'
                      : kind == 'savings'
                      ? 'Savings'
                      : widget.data.categories.first;
                  kind = v;
                  if (widget.entry == null && category == previousDefault) {
                    category = v == 'income'
                        ? 'Salary'
                        : v == 'savings'
                        ? 'Savings'
                        : widget.data.categories.first;
                  }
                });
              },
            ),
          ),
        spaced(
          TextField(
            controller: amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: const TextStyle(
              fontFamily: 'Geist Mono',
              fontSize: 17,
              fontWeight: FontWeight.w600,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
            decoration: InputDecoration(
              labelText:
                  'Amount · ${widget.entry?.currency ?? widget.data.currency}',
            ),
          ),
        ),
        spaced(
          Row(
            children: [
              Expanded(
                child: _FormPickerButton(
                  icon: LucideIcons.calendar,
                  label: 'Date',
                  text: DateFormat('d MMM yyyy').format(calendarDate(day)),
                  onTap: () async {
                    final d = await showWheelDatePicker(
                      context: c,
                      initialDate: calendarDate(day),
                      firstDate: DateTime(2000),
                      lastDate: DateTime(2100),
                    );
                    if (d != null && mounted) {
                      setState(() => day = dayKey(d));
                    }
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _FormPickerButton(
                  icon: LucideIcons.clock,
                  label: 'Time',
                  text: executedTime == null
                      ? 'Not set'
                      : DateFormat(
                          widget.data.prefs['clockFormat'] == '12'
                              ? 'h:mm a'
                              : 'HH:mm',
                        ).format(
                          DateTime(
                            2000,
                            1,
                            1,
                            executedTime!.hour,
                            executedTime!.minute,
                          ),
                        ),
                  onTap: () async {
                    final t = await showWheelTimePicker(
                      context: c,
                      initialTime: executedTime ?? TimeOfDay.now(),
                    );
                    if (t != null && mounted) {
                      setState(() {
                        executedTime = t;
                        _timeEdited = true;
                      });
                    }
                  },
                ),
              ),
            ],
          ),
        ),
        spaced(
          Row(
            children: [
              Expanded(
                child: selectField(
                  'Category',
                  category,
                  {...widget.data.categories, category}.toList(),
                  (v) => setState(() => category = v),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: selectField(
                  'Payment method',
                  method,
                  {
                    ...widget.data.walletMethods,
                    ...widget.data.methods,
                    method,
                  }.toList(),
                  (v) => setState(() => method = v),
                ),
              ),
            ],
          ),
        ),
        spaced(
          TextField(
            controller: note,
            decoration: const InputDecoration(labelText: 'Note (optional)'),
            maxLines: 2,
          ),
        ),
      ],
    ),
  );
}

class RuleForm extends ConsumerStatefulWidget {
  final AppData data;
  final Rule? rule;
  final String? initialMethod;
  const RuleForm({
    super.key,
    required this.data,
    this.rule,
    this.initialMethod,
  });
  @override
  ConsumerState<RuleForm> createState() => _RuleFormState();
}

class _RuleFormState extends ConsumerState<RuleForm> {
  late TextEditingController title, amount, quantity;
  late String kind, basis, cadence, category, method, start;
  String? finish;
  bool saving = false;
  @override
  void initState() {
    super.initState();
    final r = widget.rule;
    title = TextEditingController(text: r?.title ?? '');
    basis = r?.basis ?? 'fixed';
    amount = TextEditingController(
      text: r == null
          ? ''
          : editableMoney(r.amount, basis == 'fixed' ? r.currency : 'PHP'),
    );
    quantity = TextEditingController(text: '${r?.quantity ?? 1}');
    kind = r?.kind ?? 'expense';
    cadence = r?.cadence ?? 'monthly';
    category = r?.category ?? widget.data.categories.first;
    method = r?.method ?? widget.initialMethod ?? widget.data.methods.first;
    start = r?.start ?? dayKey(DateTime.now());
    finish = r?.finish;
  }

  @override
  void dispose() {
    title.dispose();
    amount.dispose();
    quantity.dispose();
    super.dispose();
  }

  Future<void> save() async {
    try {
      if (title.text.trim().isEmpty) {
        throw const FormatException('Give this rule a name.');
      }
      final value = parseMoney(
        amount.text,
        basis == 'fixed'
            ? widget.rule?.currency ?? widget.data.currency
            : 'PHP',
      );
      final q = int.tryParse(quantity.text);
      if (q == null || q < 1 || q > 100000 || value <= 0) {
        throw const FormatException('Use a positive amount and quantity.');
      }
      if (BigInt.from(value) * BigInt.from(q) > BigInt.from(9000000000000000)) {
        throw const FormatException('Amount × quantity is too large.');
      }
      if (basis != 'fixed' && value > 10000) {
        throw const FormatException('Percentage must be between 0 and 100.');
      }
      if (finish != null && finish!.compareTo(start) < 0) {
        throw const FormatException('End date must follow the start date.');
      }
      setState(() {
        saving = true;
      });
      final db = ref.read(databaseProvider);
      await db
          .into(db.rules)
          .insertOnConflictUpdate(
            Rule(
              id: widget.rule?.id ?? newId(),
              title: title.text.trim(),
              kind: kind,
              amount: value,
              currency: widget.rule?.currency ?? widget.data.currency,
              quantity: q,
              basis: basis,
              cadence: cadence,
              start: start,
              finish: finish,
              category: category,
              method: method,
              position: widget.rule?.position ?? widget.data.rules.length,
            ),
          );
      if (mounted) {
        dataToast(
          context,
          'Planner rule',
          widget.rule == null ? DataAction.saved : DataAction.updated,
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          saving = false;
        });
        toast(
          context,
          e is FormatException ? e.message : 'Could not save rule. Try again.',
          error: true,
        );
      }
    }
  }

  @override
  Widget build(BuildContext c) => PanelContent(
    header: PanelHeading(
      title: widget.rule == null ? 'Plan a transaction' : 'Edit planner rule',
    ),
    footer: PanelActions(
      children: [
        AppButton(label: 'Save rule', busy: saving, onPressed: save),
        AppButton(
          label: 'Cancel',
          quiet: true,
          onPressed: () => Navigator.pop(c),
        ),
      ],
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        spaced(
          TextField(
            controller: title,
            decoration: const InputDecoration(
              labelText: 'Name, e.g. Rent or Payday savings',
            ),
          ),
        ),
        spaced(
          _KindSegmentedControl(
            value: kind,
            onChanged: (v) => setState(() => kind = v),
          ),
        ),
        spaced(
          Row(
            children: [
              Expanded(
                child: selectField(
                  'Calculation',
                  basis,
                  ['fixed', 'income', 'expenses', 'net'],
                  (v) => setState(() {
                    basis = v;
                    amount.clear();
                  }),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: selectField('Repeat', cadence, [
                  'once',
                  'daily',
                  'weekly',
                  'monthly',
                ], (v) => setState(() => cadence = v)),
              ),
            ],
          ),
        ),
        SizeTransitionPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              spaced(
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 3,
                      child: TextField(
                        controller: amount,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        style: const TextStyle(
                          fontFamily: 'Geist Mono',
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                        decoration: InputDecoration(
                          labelText: basis == 'fixed'
                              ? 'Amount · ${widget.rule?.currency ?? widget.data.currency}'
                              : '% of $basis',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: quantity,
                        keyboardType: TextInputType.number,
                        style: const TextStyle(
                          fontFamily: 'Geist Mono',
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                        decoration: const InputDecoration(labelText: 'Qty'),
                      ),
                    ),
                  ],
                ),
              ),
              if (basis != 'fixed')
                spaced(
                  Text(
                    'Calculated from actual records in the occurrence’s month.',
                    style: TextStyle(
                      fontSize: 12,
                      color: Theme.of(c).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
            ],
          ),
        ),
        spaced(
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _FormPickerButton(
                    compact: cadence != 'once',
                    icon: LucideIcons.calendar,
                    label: 'Starts',
                    text: start,
                    onTap: () async {
                      final d = await showWheelDatePicker(
                        context: c,
                        initialDate: calendarDate(start),
                        firstDate: DateTime(2000),
                        lastDate: DateTime(2100),
                      );
                      if (d != null && mounted) {
                        setState(() => start = dayKey(d));
                      }
                    },
                  ),
                ),
                if (cadence != 'once') ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: _FormPickerButton(
                      compact: true,
                      icon: LucideIcons.calendarCheck2,
                      label: 'Ends',
                      text: finish ?? 'No end date',
                      trailing: finish == null
                          ? null
                          : IconButton(
                              tooltip: 'Remove end date',
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints.tightFor(
                                width: 24,
                                height: 24,
                              ),
                              style: IconButton.styleFrom(
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                minimumSize: const Size(24, 24),
                                padding: EdgeInsets.zero,
                              ),
                              visualDensity: VisualDensity.compact,
                              onPressed: withFeedback(
                                () => setState(() => finish = null),
                              ),
                              icon: const Icon(LucideIcons.x, size: 14),
                            ),
                      onTap: () async {
                        final d = await showWheelDatePicker(
                          context: c,
                          initialDate: calendarDate(finish ?? start),
                          firstDate: calendarDate(start),
                          lastDate: DateTime(2100),
                        );
                        if (d != null && mounted) {
                          setState(() => finish = dayKey(d));
                        }
                      },
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        spaced(
          Row(
            children: [
              Expanded(
                child: selectField(
                  'Category',
                  category,
                  {...widget.data.categories, category}.toList(),
                  (v) => setState(() => category = v),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: selectField(
                  'Payment method',
                  method,
                  {
                    ...widget.data.walletMethods,
                    ...widget.data.methods,
                    method,
                  }.toList(),
                  (v) => setState(() => method = v),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _KindSegmentedControl extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;
  const _KindSegmentedControl({required this.value, required this.onChanged});

  static const _options = [
    (id: 'expense', label: 'Expense', icon: LucideIcons.arrowUpRight),
    (id: 'income', label: 'Income', icon: LucideIcons.arrowDownLeft),
    (id: 'savings', label: 'Savings', icon: LucideIcons.piggyBank),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final tokens = Design.styleOf(context);
    final outerRadius = tokens.controlRadius;
    final innerRadius = (outerRadius - 3).clamp(3.0, 14.0).toDouble();
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(outerRadius),
        border: Border.all(
          color: colors.outlineVariant,
          width: tokens.borderWidth,
        ),
      ),
      child: Row(
        children: [
          for (var i = 0; i < _options.length; i++) ...[
            if (i > 0) const SizedBox(width: 3),
            Expanded(
              child: _buildSegment(
                context,
                colors: colors,
                tokens: tokens,
                innerRadius: innerRadius,
                dark: dark,
                id: _options[i].id,
                label: _options[i].label,
                icon: _options[i].icon,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSegment(
    BuildContext context, {
    required ColorScheme colors,
    required AppStyleTokens tokens,
    required double innerRadius,
    required bool dark,
    required String id,
    required String label,
    required IconData icon,
  }) {
    final active = value == id;
    final accent = switch (id) {
      'expense' => colors.error,
      'savings' => tokens.savingsColor,
      _ => tokens.positiveColor,
    };
    return Semantics(
      button: true,
      selected: active,
      label: label,
      child: AnimatedContainer(
        duration: Motion.duration(context, 160),
        curve: Motion.curve,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(innerRadius),
          color: active
              ? accent.withValues(alpha: dark ? .20 : .12)
              : Colors.transparent,
          border: active
              ? Border.all(
                  color: accent.withValues(alpha: dark ? .50 : .35),
                  width: tokens.borderWidth,
                )
              : Border.all(
                  color: Colors.transparent,
                  width: tokens.borderWidth,
                ),
        ),
        child: Material(
          type: MaterialType.transparency,
          borderRadius: BorderRadius.circular(innerRadius),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: withFeedback(() {
              if (!active) onChanged(id);
            }),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 9),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      icon,
                      size: 14,
                      color: active ? accent : colors.onSurfaceVariant,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      label,
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                        color: active ? accent : colors.onSurfaceVariant,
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

class _FormPickerButton extends StatelessWidget {
  final IconData icon;
  final String? label;
  final String text;
  final Color? accent;
  final VoidCallback onTap;
  final bool compact;
  final Widget? trailing;
  const _FormPickerButton({
    required this.icon,
    this.label,
    required this.text,
    this.accent,
    required this.onTap,
    this.compact = false,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final tokens = Design.styleOf(context);
    final iconColor = accent ?? colors.onSurfaceVariant;
    final iconBoxRadius = (tokens.controlRadius - 4)
        .clamp(4.0, 12.0)
        .toDouble();
    return Material(
      color: colors.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(tokens.controlRadius),
        side: BorderSide(
          color: colors.outlineVariant,
          width: tokens.borderWidth,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: withFeedback(onTap),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: compact ? 50 : 52),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 11 : 14,
              vertical: compact ? 8 : 9,
            ),
            child: compact
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(icon, size: 13, color: iconColor),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              label ?? '',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10.5,
                                letterSpacing: 0.3,
                                fontWeight: FontWeight.w600,
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ),
                          ?trailing,
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        text,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.25,
                          fontWeight: FontWeight.w600,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: colors.onSurface,
                        ),
                      ),
                    ],
                  )
                : Row(
                    children: [
                      Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: accent != null
                              ? accent!.withValues(alpha: dark ? .16 : .10)
                              : colors.surface,
                          borderRadius: BorderRadius.circular(iconBoxRadius),
                          border: Border.all(
                            width: tokens.borderWidth,
                            color: accent != null
                                ? accent!.withValues(alpha: dark ? .35 : .24)
                                : colors.outlineVariant,
                          ),
                        ),
                        child: Icon(icon, size: 15, color: iconColor),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (label != null) ...[
                              Text(
                                label!,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  letterSpacing: 0.4,
                                  fontWeight: FontWeight.w600,
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 2),
                            ],
                            Text(
                              text,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                                color: colors.onSurface,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      trailing ??
                          Icon(
                            LucideIcons.chevronRight,
                            size: 16,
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
