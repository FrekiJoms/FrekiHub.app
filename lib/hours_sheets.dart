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
  const _HoursLink(this.label, this.icon, this.onPressed, {this.pill = false});
  final String label;
  final IconData icon;
  final VoidCallback onPressed;
  final bool pill;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final tokens = Design.styleOf(context);
    final pillRadius = (tokens.controlRadius - 2).clamp(4.0, 20.0);
    if (pill) {
      final text = Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: colors.primary,
        ),
      );
      return Material(
        color: colors.primary.withValues(alpha: dark ? .14 : .09),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(pillRadius),
          side: BorderSide(
            color: colors.primary.withValues(alpha: dark ? .38 : .26),
            width: tokens.borderWidth,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(pillRadius),
          onTap: withFeedback(onPressed),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 13.5, color: colors.primary),
                const SizedBox(width: 5),
                text,
              ],
            ),
          ),
        ),
      );
    }
    return TextButton.icon(
      onPressed: withFeedback(onPressed),
      icon: Icon(icon, size: 15),
      label: Text(label),
    );
  }
}

class _HoursRow extends StatelessWidget {
  const _HoursRow(
    this.label,
    this.value, {
    this.onTap,
    this.emphasize = false,
    this.valueColor,
  });
  final String label, value;
  final VoidCallback? onTap;
  final bool emphasize;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final tokens = Design.styleOf(context);
    return InkWell(
      borderRadius: BorderRadius.circular(
        (tokens.controlRadius - 4).clamp(4.0, 16.0),
      ),
      onTap: onTap == null ? null : withFeedback(onTap),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: onTap == null ? 32 : 44),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: emphasize ? FontWeight.w700 : FontWeight.w500,
                  color: emphasize ? colors.onSurface : colors.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                value,
                textAlign: TextAlign.end,
                style: TextStyle(
                  fontFamily: 'Geist Mono',
                  fontFeatures: const [FontFeature.tabularFigures()],
                  fontSize: 13.5,
                  color:
                      valueColor ??
                      (onTap != null
                          ? colors.primary
                          : emphasize
                          ? colors.onSurface
                          : colors.onSurface),
                  fontWeight: emphasize ? FontWeight.w700 : FontWeight.w600,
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
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final tokens = Design.styleOf(context);
    return Column(
      children: [
        _HoursRow('Actual', _workDuration(actual ?? totals.gross)),
        if (totals.net != totals.credited)
          _HoursRow('Net before rounding', _workDuration(totals.net)),
        _HoursRow('Regular', _workDuration(totals.regular)),
        _HoursRow(
          'Overtime',
          _workDuration(totals.overtime),
          valueColor: totals.overtime > 0
              ? tokens.positiveColor
              : colors.onSurfaceVariant,
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Divider(
            height: 1,
            thickness: tokens.borderWidth,
            color: colors.outlineVariant.withValues(alpha: .75),
          ),
        ),
        _HoursRow('Credited', _workDuration(totals.credited), emphasize: true),
      ],
    );
  }
}

class _BatchPalette {
  const _BatchPalette({
    required this.background,
    required this.border,
    required this.accent,
    required this.label,
    required this.icon,
  });

  final Color background, border, accent;
  final String label;
  final IconData icon;
}

_BatchPalette _batchPalette(
  BuildContext context,
  OvertimeStatus status,
  bool paymentRecorded,
) {
  final colors = Theme.of(context).colorScheme;
  final dark = Theme.of(context).brightness == Brightness.dark;
  final tokens = Design.styleOf(context);
  final chart = Design.chartOf(context);
  if (status == OvertimeStatus.received && paymentRecorded) {
    final accent = tokens.positiveColor;
    return _BatchPalette(
      background: Color.alphaBlend(
        accent.withValues(alpha: dark ? .11 : .06),
        colors.surface,
      ),
      border: accent.withValues(alpha: dark ? .45 : .34),
      accent: accent,
      label: 'Income received',
      icon: LucideIcons.circleCheck,
    );
  }
  if (status == OvertimeStatus.received) {
    final accent =
        Color.lerp(tokens.positiveColor, tokens.savingsColor, 0.35) ??
        tokens.positiveColor;
    return _BatchPalette(
      background: Color.alphaBlend(
        accent.withValues(alpha: dark ? .10 : .06),
        colors.surface,
      ),
      border: accent.withValues(alpha: dark ? .42 : .32),
      accent: accent,
      label: 'Received · Add income',
      icon: LucideIcons.banknote,
    );
  }
  return switch (status) {
    OvertimeStatus.filed => () {
      final accent = tokens.savingsColor;
      return _BatchPalette(
        background: Color.alphaBlend(
          accent.withValues(alpha: dark ? .10 : .05),
          colors.surface,
        ),
        border: accent.withValues(alpha: dark ? .42 : .32),
        accent: accent,
        label: 'Filed',
        icon: LucideIcons.fileCheck,
      );
    }(),
    OvertimeStatus.submitted => () {
      final accent = chart.length > 2 ? chart[2] : colors.primary;
      return _BatchPalette(
        background: Color.alphaBlend(
          accent.withValues(alpha: dark ? .10 : .06),
          colors.surface,
        ),
        border: accent.withValues(alpha: dark ? .42 : .32),
        accent: accent,
        label: 'Submitted',
        icon: LucideIcons.send,
      );
    }(),
    _ => _BatchPalette(
      background: colors.surface,
      border: colors.outlineVariant,
      accent: colors.onSurfaceVariant,
      label: 'Pending',
      icon: LucideIcons.clock,
    ),
  };
}

class _BatchSessionsTable extends StatelessWidget {
  const _BatchSessionsTable({
    required this.data,
    required this.members,
    required this.ledger,
    required this.totalOvertimeMs,
    this.estimatedPay = 0,
    this.currency,
    this.maxRows,
    this.accent,
    this.selectedIds = const {},
    this.selecting = false,
    this.onRowTap,
    this.onRowLongPress,
    this.onEditSelected,
    this.onDeleteSelected,
    this.onClearSelection,
    this.onAddSessions,
  });

  final AppData data;
  final List<Session> members;
  final WorkLedger ledger;
  final int totalOvertimeMs;
  final int estimatedPay;
  final String? currency;
  final int? maxRows;
  final Color? accent;
  final Set<String> selectedIds;
  final bool selecting;
  final ValueChanged<Session>? onRowTap;
  final ValueChanged<Session>? onRowLongPress;
  final VoidCallback? onEditSelected;
  final VoidCallback? onDeleteSelected;
  final VoidCallback? onClearSelection;
  final VoidCallback? onAddSessions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final tokens = Design.styleOf(context);
    final chipRadius = (tokens.controlRadius - 4).clamp(4.0, 16.0);
    final visible = maxRows != null && members.length > maxRows!
        ? members.take(maxRows!).toList()
        : members;
    final hidden = members.length - visible.length;
    final interactive = onRowTap != null || onRowLongPress != null;
    final headerStyle = TextStyle(
      fontFamily: 'Geist Mono',
      fontSize: 9.5,
      letterSpacing: 0.75,
      fontWeight: FontWeight.w600,
      color: colors.onSurfaceVariant,
    );
    final cellStyle = theme.textTheme.bodySmall?.copyWith(
      fontFamily: 'Geist Mono',
      fontFeatures: const [FontFeature.tabularFigures()],
      fontSize: 12,
      color: colors.onSurface,
    );
    Widget cell(
      String text,
      int flex, {
      TextAlign align = TextAlign.left,
      TextStyle? style,
      Alignment boxAlign = Alignment.centerLeft,
    }) => Expanded(
      flex: flex,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: Align(
          alignment: boxAlign,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: boxAlign,
            child: Text(text, maxLines: 1, textAlign: align, style: style),
          ),
        ),
      ),
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow.withValues(alpha: dark ? .72 : .65),
        borderRadius: BorderRadius.circular(tokens.controlRadius),
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: dark ? .75 : .85),
          width: tokens.borderWidth,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (selecting && selectedIds.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(
                color: colors.primary.withValues(alpha: dark ? .14 : .08),
                borderRadius: BorderRadius.circular(chipRadius),
                border: Border.all(
                  color: colors.primary.withValues(alpha: dark ? .42 : .28),
                  width: tokens.borderWidth,
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${selectedIds.length} selected',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontFamily: 'Geist Mono',
                        fontFeatures: const [FontFeature.tabularFigures()],
                        fontWeight: FontWeight.w700,
                        color: colors.primary,
                      ),
                    ),
                  ),
                  if (selectedIds.length == 1 && onEditSelected != null) ...[
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        minimumSize: const Size(0, 30),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: withFeedback(onEditSelected),
                      icon: const Icon(LucideIcons.pencil, size: 12.5),
                      label: const Text(
                        'Edit',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 2),
                  ],
                  if (onDeleteSelected != null)
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        minimumSize: const Size(0, 30),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        foregroundColor: colors.error,
                      ),
                      onPressed: withFeedback(onDeleteSelected),
                      icon: const Icon(LucideIcons.trash2, size: 12.5),
                      label: const Text(
                        'Delete',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  if (onClearSelection != null)
                    IconButton(
                      tooltip: 'Clear selection',
                      style: IconButton.styleFrom(
                        minimumSize: const Size(28, 28),
                        padding: EdgeInsets.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: withFeedback(onClearSelection),
                      icon: Icon(
                        LucideIcons.x,
                        size: 14,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
          ],
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                cell('DATE', 30, style: headerStyle),
                cell('START', 23, style: headerStyle),
                cell('END', 23, style: headerStyle),
                cell(
                  'TOTAL HRS',
                  24,
                  align: TextAlign.right,
                  boxAlign: Alignment.centerRight,
                  style: headerStyle,
                ),
              ],
            ),
          ),
          Divider(
            height: 1,
            thickness: tokens.borderWidth,
            color: colors.outlineVariant.withValues(alpha: dark ? .70 : .80),
          ),
          for (var i = 0; i < visible.length; i++) ...[
            () {
              final s = visible[i];
              final totals = ledger.bySession[s.id];
              final isSelected = selecting && selectedIds.contains(s.id);
              final startMs = totals?.overtimeStart ?? s.started;
              final endMs = totals?.overtimeEnd ?? s.ended;
              final rowContent = Padding(
                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          flex: 30,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (isSelected) ...[
                                  Icon(
                                    LucideIcons.circleCheck,
                                    size: 13,
                                    color: colors.primary,
                                  ),
                                  const SizedBox(width: 4),
                                ],
                                Flexible(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      DateFormat('EEE, d MMM')
                                          .format(calendarDate(s.day)),
                                      maxLines: 1,
                                      style: cellStyle?.copyWith(
                                        fontFamily: 'Geist',
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        cell(
                          clockTime(data, startMs),
                          23,
                          style: cellStyle?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                        cell(
                          endMs == null ? '—' : clockTime(data, endMs),
                          23,
                          style: cellStyle?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                        cell(
                          _workDuration(totals?.overtime ?? 0),
                          24,
                          align: TextAlign.right,
                          boxAlign: Alignment.centerRight,
                          style: cellStyle?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: accent ?? colors.primary,
                          ),
                        ),
                      ],
                    ),
                    if (s.note.trim().isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Icon(
                            LucideIcons.stickyNote,
                            size: 11,
                            color: colors.onSurfaceVariant.withValues(
                              alpha: .8,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              s.note.trim(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontSize: 11,
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              );
              if (!interactive) return rowContent;
              return Material(
                color: isSelected
                    ? colors.primary.withValues(alpha: dark ? .14 : .08)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(chipRadius),
                child: InkWell(
                  borderRadius: BorderRadius.circular(chipRadius),
                  onTap: onRowTap == null
                      ? null
                      : withFeedback(() => onRowTap!(s)),
                  onLongPress: onRowLongPress == null
                      ? null
                      : () {
                          ActionFeedback.tap();
                          onRowLongPress!(s);
                        },
                  child: rowContent,
                ),
              );
            }(),
            if (i < visible.length - 1)
              Divider(
                height: 1,
                thickness: tokens.borderWidth,
                color: colors.outlineVariant.withValues(alpha: .42),
              ),
          ],
          if (hidden > 0)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                '+$hidden more ${hidden == 1 ? 'session' : 'sessions'} · Tap to view all',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
          Divider(
            height: 1,
            thickness: tokens.borderWidth,
            color: colors.outlineVariant.withValues(alpha: dark ? .75 : .85),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 7),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    estimatedPay > 0 && currency != null
                        ? 'Total · Est. ${money(estimatedPay, currency!)}'
                        : 'Total',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  _workDuration(totalOvertimeMs),
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontFamily: 'Geist Mono',
                    fontFeatures: const [FontFeature.tabularFigures()],
                    fontWeight: FontWeight.w700,
                    color: accent ?? colors.primary,
                  ),
                ),
              ],
            ),
          ),
          if (onAddSessions != null) ...[
            const SizedBox(height: 6),
            Center(
              child: Semantics(
                button: true,
                label: 'Add overtime sessions to batch',
                child: IconButton(
                  tooltip: 'Add overtime sessions',
                  style: IconButton.styleFrom(
                    minimumSize: const Size(34, 34),
                    padding: EdgeInsets.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    backgroundColor: colors.surface,
                    side: BorderSide(
                      color: colors.outlineVariant,
                      width: tokens.borderWidth,
                    ),
                  ),
                  onPressed: withFeedback(onAddSessions),
                  icon: Icon(LucideIcons.plus, size: 16, color: colors.primary),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _BatchReceiptCard extends StatelessWidget {
  const _BatchReceiptCard({
    required this.data,
    required this.payment,
    required this.palette,
    this.compact = false,
  });

  final AppData data;
  final Entry? payment;
  final _BatchPalette palette;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final tokens = Design.styleOf(context);
    final iconRadius = (tokens.controlRadius - 3).clamp(4.0, 16.0);
    final entry = payment;
    final body = Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 10 : 12,
        vertical: compact ? 8 : 10,
      ),
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          palette.accent.withValues(alpha: dark ? .14 : .08),
          colors.surface,
        ),
        borderRadius: BorderRadius.circular(tokens.controlRadius),
        border: Border.all(
          color: palette.accent.withValues(alpha: dark ? .42 : .32),
          width: tokens.borderWidth,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: palette.accent.withValues(alpha: dark ? .18 : .12),
              borderRadius: BorderRadius.circular(iconRadius),
              border: Border.all(
                color: palette.accent.withValues(alpha: dark ? .32 : .24),
                width: tokens.borderWidth,
              ),
            ),
            child: Icon(
              LucideIcons.receiptText,
              size: 15,
              color: palette.accent,
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry == null
                      ? 'Income received · Recorded'
                      : 'Income received · ${money(entry.amount, entry.currency)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: palette.accent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (entry != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    '${walletMethodName(entry.method)} · ${entry.category} · ${displayDate(data, calendarDate(entry.day))}'
                    '${!compact && entry.note.isNotEmpty ? '\n${entry.note}' : ''}',
                    maxLines: compact ? 1 : 3,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontSize: 11.5,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (entry != null) ...[
            const SizedBox(width: 6),
            Text(
              'Receipt',
              style: theme.textTheme.labelSmall?.copyWith(
                color: palette.accent,
                fontWeight: FontWeight.w700,
              ),
            ),
            Icon(LucideIcons.chevronRight, size: 14, color: palette.accent),
          ],
        ],
      ),
    );
    if (entry == null) return body;
    return InkWell(
      borderRadius: BorderRadius.circular(tokens.controlRadius),
      onTap: withFeedback(
        () => panel(
          context,
          EntryForm(data: data, day: entry.day, kind: 'income', entry: entry),
        ),
      ),
      child: body,
    );
  }
}

class _RenameBatchSheet extends ConsumerStatefulWidget {
  const _RenameBatchSheet(this.data, this.batchId);
  final AppData data;
  final String batchId;

  @override
  ConsumerState<_RenameBatchSheet> createState() => _RenameBatchSheetState();
}

class _RenameBatchSheetState extends ConsumerState<_RenameBatchSheet> {
  late final _controller = TextEditingController(
    text: widget.data.prefs[WorkHoursBook.nameKey(widget.batchId)] ?? '',
  );
  bool _busy = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy) return;
    setState(() => _busy = true);
    await guarded(context, () async {
      await ref
          .read(databaseProvider)
          .renameOvertimeBatch(widget.batchId, _controller.text);
      if (!mounted) return;
      dataToast(context, 'Batch name', DataAction.updated);
      Navigator.pop(context);
    });
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => PanelContent(
    header: const PanelHeading(title: 'Rename batch'),
    footer: AppButton(label: 'Save name', busy: _busy, onPressed: _save),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _controller,
          autofocus: true,
          maxLength: 60,
          textCapitalization: TextCapitalization.sentences,
          onSubmitted: (_) => _save(),
          decoration: InputDecoration(
            labelText: 'Batch name',
            hintText: 'e.g. December OT',
            helperText: 'Leave blank to use ${_batchLabel(widget.batchId)}.',
          ),
        ),
      ],
    ),
  );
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
    final colors = Theme.of(context).colorScheme;
    final tokens = Design.styleOf(context);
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
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: colors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(tokens.cardRadius),
              border: Border.all(
                color: colors.outlineVariant,
                width: tokens.borderWidth,
              ),
            ),
            child: _HoursTotals(data.workLedger.combined(sessions)),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(tokens.cardRadius),
              border: Border.all(
                color: colors.outlineVariant,
                width: tokens.borderWidth,
              ),
            ),
            child: Column(
              children: [
                for (var i = 0; i < sessions.length; i++) ...[
                  Padding(
                    padding: EdgeInsets.only(
                      bottom: sessions[i].note.trim().isNotEmpty ? 4 : 0,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _HoursRow(
                          '${sessionDate(data, sessions[i])} · ${clockTime(data, sessions[i].started)}',
                          WorkLedger.complete(sessions[i])
                              ? '${_workDuration(sessions[i].ended! - sessions[i].started)} actual'
                              : 'Incomplete',
                        ),
                        if (sessions[i].note.trim().isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Row(
                              children: [
                                Icon(
                                  LucideIcons.stickyNote,
                                  size: 11,
                                  color: colors.onSurfaceVariant.withValues(
                                    alpha: .8,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    sessions[i].note.trim(),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelSmall
                                        ?.copyWith(
                                          fontSize: 11,
                                          color: colors.onSurfaceVariant,
                                        ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (i < sessions.length - 1)
                    Divider(
                      height: 1,
                      thickness: tokens.borderWidth,
                      color: colors.outlineVariant.withValues(alpha: .55),
                    ),
                ],
              ],
            ),
          ),
          if (!canGroup)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                'A batch needs completed, ungrouped overtime sessions.',
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: colors.onSurfaceVariant),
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
  bool _showDetails = false;
  bool _selecting = false;
  final Set<String> _selectedIds = {};

  void _income(AppData data, WorkTotals totals, int estimatedAmount) => panel(
    context,
    EntryForm(
      data: data,
      day: dayKey(DateTime.now()),
      kind: 'income',
      overtimeBatchId: widget.id,
      overtimeTotal: totals.overtime,
      overtimeEstimatedAmount: estimatedAmount > 0 ? estimatedAmount : null,
    ),
  );

  Future<void> _setStatus(
    AppData data,
    WorkTotals totals,
    int estimatedAmount,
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
      if (prompt) _income(data, totals, estimatedAmount);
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

  Future<void> _editSelected(
    AppData data,
    List<Session> members,
    WorkLedger ledger,
  ) async {
    if (_selectedIds.length != 1) return;
    final id = _selectedIds.first;
    final session = members.where((m) => m.id == id).firstOrNull;
    if (session == null) return;
    final updated = await panel<bool>(
      context,
      _EditBatchSessionSheet(
        data: data,
        batchId: widget.id,
        session: session,
        totals: ledger.bySession[id],
      ),
    );
    if (updated == true && mounted) {
      setState(() {
        _selecting = false;
        _selectedIds.clear();
      });
    }
  }

  Future<void> _deleteSelected(Set<String> ids) async {
    if (ids.isEmpty || busy) return;
    final n = ids.length;
    final confirmed = await confirm(
      context,
      'Remove from batch?',
      'Remove $n ${n == 1 ? 'session' : 'sessions'} from this batch? The session records themselves will be kept.',
      action: 'Remove',
    );
    if (!confirmed || !mounted) return;
    setState(() => busy = true);
    await guarded(context, () async {
      final deletedBatch = await ref
          .read(databaseProvider)
          .removeSessionsFromOvertimeBatch(widget.id, ids);
      if (!mounted) return;
      if (deletedBatch) {
        dataToast(context, 'Overtime batch', DataAction.deleted);
        Navigator.pop(context);
      } else {
        dataToast(context, 'Overtime batch', DataAction.updated);
        setState(() {
          _selecting = false;
          _selectedIds.clear();
        });
      }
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
      ..sort((a, b) {
        final byDay = a.day.compareTo(b.day);
        if (byDay != 0) return byDay;
        final byStart = a.started.compareTo(b.started);
        if (byStart != 0) return byStart;
        return a.id.compareTo(b.id);
      });
    final memberIds = {for (final m in members) m.id};
    final activeSelected = _selectedIds.intersection(memberIds);
    if (_selecting && activeSelected.isEmpty) {
      _selecting = false;
      _selectedIds.clear();
    }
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
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final tokens = Design.styleOf(context);
    final chipRadius = (tokens.controlRadius - 4).clamp(4.0, 16.0);

    return PanelContent(
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          PanelHeading(
            title: data.batchName(batch.id),
            trailing: IconButton(
              tooltip: 'Rename batch',
              onPressed: busy
                  ? null
                  : withFeedback(
                      () => panel(context, _RenameBatchSheet(data, batch.id)),
                    ),
              icon: const Icon(LucideIcons.pencil, size: 18),
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Builder(
                builder: (anchor) => SkeletonValue(
                  loading: busy,
                  semanticsLabel: 'Updating overtime batch',
                  child: Semantics(
                    button: !batch.paymentRecorded,
                    label: batch.paymentRecorded
                        ? 'Status: ${palette.label}, locked after payment'
                        : 'Status, currently ${palette.label}',
                    child: Material(
                      color: palette.accent.withValues(alpha: dark ? .16 : .11),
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
                        onTap: busy || batch.paymentRecorded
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
                                  _setStatus(data, totals, estimated, next);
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
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 7,
                  vertical: 2.5,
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
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: colors.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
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
              onPressed: busy ? null : () => _income(data, totals, estimated),
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _BatchSessionsTable(
            data: data,
            members: members,
            ledger: ledger,
            totalOvertimeMs: totals.overtime,
            estimatedPay: !batch.paymentRecorded ? estimated : 0,
            currency: data.currency,
            accent: palette.accent,
            selecting: _selecting,
            selectedIds: activeSelected,
            onRowLongPress: (session) {
              if (batch.paymentRecorded) {
                toast(
                  context,
                  'Paid batches cannot be edited.',
                  icon: LucideIcons.info,
                );
                return;
              }
              setState(() {
                _selecting = true;
                _selectedIds
                  ..clear()
                  ..add(session.id);
              });
            },
            onRowTap: _selecting
                ? (session) {
                    setState(() {
                      if (!_selectedIds.remove(session.id)) {
                        _selectedIds.add(session.id);
                      }
                      if (_selectedIds.isEmpty) {
                        _selecting = false;
                      }
                    });
                  }
                : null,
            onEditSelected: !batch.paymentRecorded
                ? () => _editSelected(data, members, ledger)
                : null,
            onDeleteSelected: !batch.paymentRecorded
                ? () => _deleteSelected(Set.of(activeSelected))
                : null,
            onClearSelection: () => setState(() {
              _selecting = false;
              _selectedIds.clear();
            }),
            onAddSessions: !batch.paymentRecorded
                ? () => _openAddToBatch(context, data, batch.id)
                : null,
          ),
          const SizedBox(height: 12),
          Material(
            color: colors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(tokens.cardRadius),
              side: BorderSide(
                color: colors.outlineVariant,
                width: tokens.borderWidth,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                InkWell(
                  onTap: withFeedback(
                    () => setState(() => _showDetails = !_showDetails),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            batch.paymentRecorded
                                ? 'Details & receipt'
                                : 'Hours breakdown',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          batch.paymentRecorded
                              ? 'Income received'
                              : 'Credited ${_workDuration(totals.credited)}',
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontFamily: 'Geist Mono',
                            fontFeatures: const [FontFeature.tabularFigures()],
                            color: batch.paymentRecorded
                                ? palette.accent
                                : colors.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          _showDetails
                              ? LucideIcons.chevronUp
                              : LucideIcons.chevronDown,
                          size: 16,
                          color: colors.onSurfaceVariant,
                        ),
                      ],
                    ),
                  ),
                ),
                if (_showDetails) ...[
                  Divider(
                    height: 1,
                    thickness: tokens.borderWidth,
                    color: colors.outlineVariant.withValues(alpha: .75),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _HoursTotals(totals),
                        if (!batch.paymentRecorded && rawEstimated > 0) ...[
                          const SizedBox(height: 6),
                          _HoursRow(
                            'Est. pay · ${money(batchPolicy.hourlyRate, rateCurrency)}/hr',
                            money(rawEstimated, rateCurrency),
                            valueColor: palette.accent,
                          ),
                        ],
                        if (batch.paymentRecorded) ...[
                          const SizedBox(height: 10),
                          _BatchReceiptCard(
                            data: data,
                            payment: payment,
                            palette: palette,
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (!batch.paymentRecorded) ...[
            const SizedBox(height: 6),
            AppButton(
              label: 'Ungroup',
              quiet: true,
              destructive: true,
              onPressed: busy ? null : _dissolve,
            ),
          ],
        ],
      ),
    );
  }
}

class _EditBatchSessionSheet extends ConsumerStatefulWidget {
  const _EditBatchSessionSheet({
    required this.data,
    required this.batchId,
    required this.session,
    required this.totals,
  });

  final AppData data;
  final String batchId;
  final Session session;
  final WorkTotals? totals;

  @override
  ConsumerState<_EditBatchSessionSheet> createState() =>
      _EditBatchSessionSheetState();
}

class _EditBatchSessionSheetState
    extends ConsumerState<_EditBatchSessionSheet> {
  static int _minuteOnDay(String day, int epochMs, {required bool isEnd}) {
    final dayDate = calendarDate(day);
    final local = DateTime.fromMillisecondsSinceEpoch(epochMs);
    if (dayKey(local) != day) {
      if (isEnd && local.isAfter(dayDate)) return 1440;
      return 0;
    }
    final mins = local.hour * 60 + local.minute;
    return isEnd ? mins.clamp(0, 1440) : mins.clamp(0, 1439);
  }

  late final int _clockInMin;
  late final int _initialStartMin;
  late int _startMin;
  late int _endMin;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _clockInMin = _minuteOnDay(
      widget.session.day,
      widget.session.started,
      isEnd: false,
    );
    _startMin = _minuteOnDay(
      widget.session.day,
      widget.totals?.overtimeStart ?? widget.session.started,
      isEnd: false,
    );
    _initialStartMin = _startMin;
    _endMin = _minuteOnDay(
      widget.session.day,
      widget.totals?.overtimeEnd ?? widget.session.ended!,
      isEnd: true,
    );
  }

  Future<void> _pickTime({required bool isStart}) async {
    if (_saving) return;
    final initial = isStart ? _startMin : _endMin;
    final chosen = await showWheelTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: initial ~/ 60 % 24, minute: initial % 60),
    );
    if (chosen == null || !mounted) return;
    final minute = chosen.hour * 60 + chosen.minute;
    setState(() {
      if (isStart) {
        _startMin = minute;
      } else {
        _endMin = minute == 0 ? 1440 : minute;
      }
    });
  }

  Future<void> _save() async {
    if (_saving || _startMin < _clockInMin || _endMin <= _startMin) return;
    setState(() => _saving = true);
    await guarded(context, () async {
      await ref
          .read(databaseProvider)
          .updateBatchSessionOvertime(
            widget.batchId,
            widget.session.id,
            startMinute: _startMin,
            endMinute: _endMin,
            startChanged: _startMin != _initialStartMin,
          );
      if (!mounted) return;
      dataToast(context, 'Overtime session', DataAction.updated);
      Navigator.pop(context, true);
    });
    if (mounted) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tokens = Design.styleOf(context);
    final beforeClockIn = _startMin < _clockInMin;
    final valid = !beforeClockIn && _endMin > _startMin;
    final lengthLabel = valid
        ? _workDuration((_endMin - _startMin) * Duration.millisecondsPerMinute)
        : '';
    final clockInLabel = _overtimeTimeLabel(widget.data, _clockInMin);
    final note = widget.session.note.trim();

    return PanelContent(
      header: const PanelHeading(title: 'Edit overtime'),
      footer: PanelActions(
        children: [
          AppButton(
            label: 'Save',
            busy: _saving,
            onPressed: _saving || !valid ? null : _save,
          ),
          AppButton(
            label: 'Cancel',
            quiet: true,
            onPressed: () => Navigator.pop(context, false),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            _overtimeDayLabel(widget.session.day),
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Session clock-in $clockInLabel',
            style: theme.textTheme.labelSmall?.copyWith(
              fontFamily: 'Geist Mono',
              fontFeatures: const [FontFeature.tabularFigures()],
              color: colors.onSurfaceVariant,
            ),
          ),
          if (note.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              note,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _OvertimeTimeCard(
                  label: 'Start',
                  value: _overtimeTimeLabel(widget.data, _startMin),
                  onTap: _saving ? null : () => _pickTime(isStart: true),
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
                  label: 'End',
                  value: _overtimeTimeLabel(widget.data, _endMin),
                  onTap: _saving ? null : () => _pickTime(isStart: false),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
            decoration: BoxDecoration(
              color: valid
                  ? tokens.positiveColor.withValues(
                      alpha: theme.brightness == Brightness.dark ? .12 : .07,
                    )
                  : colors.error.withValues(alpha: .10),
              borderRadius: BorderRadius.circular(tokens.controlRadius),
              border: Border.all(
                color: valid
                    ? tokens.positiveColor.withValues(
                        alpha: theme.brightness == Brightness.dark ? .38 : .26,
                      )
                    : colors.error.withValues(alpha: .35),
                width: tokens.borderWidth,
              ),
            ),
            child: Row(
              children: [
                if (!valid) ...[
                  Icon(LucideIcons.circleAlert, size: 15, color: colors.error),
                  const SizedBox(width: 6),
                ],
                Expanded(
                  child: Text(
                    valid
                        ? 'Overtime duration'
                        : beforeClockIn
                        ? 'Start cannot be earlier than clock-in ($clockInLabel).'
                        : 'End time must be after start time.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: valid ? colors.onSurfaceVariant : colors.error,
                    ),
                  ),
                ),
                if (valid)
                  Text(
                    lengthLabel,
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontFamily: 'Geist Mono',
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: tokens.positiveColor,
                      fontWeight: FontWeight.w700,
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
  bool busy = false, togglingDayOt = false;

  Future<void> _toggleAllDayOt(String day, bool enable) async {
    if (busy || togglingDayOt) return;
    setState(() => togglingDayOt = true);
    await guarded(context, () async {
      final changed = await ref.read(databaseProvider).setAllDayOvertimeDates({
        day,
      }, enabled: enable);
      if (!mounted || changed == 0) return;
      dataToast(
        context,
        'All-day overtime',
        enable ? DataAction.saved : DataAction.deleted,
      );
    });
    if (mounted) setState(() => togglingDayOt = false);
  }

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
    final isAllDayOt = data.workPolicy.overtimeDates[s.day]?.allDay == true;
    final policy = batch == null
        ? data.workPolicy
        : WorkPolicy.decode(batch.policy);
    final colors = Theme.of(context).colorScheme;
    final tokens = Design.styleOf(context);
    return PanelContent(
      header: const PanelHeading(title: 'Session hours'),
      footer: AppButton(label: 'Save hours', busy: busy, onPressed: save),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: colors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(tokens.cardRadius),
              border: Border.all(
                color: colors.outlineVariant,
                width: tokens.borderWidth,
              ),
            ),
            child: Column(
              children: [
                _HoursTotals(totals, actual: s.ended! - s.started),
                _HoursRow(
                  'Overtime eligibility',
                  policy.includes(s.kind) ? 'Eligible' : 'Ineligible',
                  valueColor: policy.includes(s.kind)
                      ? tokens.positiveColor
                      : colors.onSurfaceVariant,
                ),
              ],
            ),
          ),
          if (batch == null) ...[
            const SizedBox(height: 10),
            Material(
              color: colors.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(tokens.controlRadius),
                side: BorderSide(
                  color: isAllDayOt
                      ? colors.primary.withValues(alpha: .42)
                      : colors.outlineVariant,
                  width: tokens.borderWidth,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 2,
                ),
                child: SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: const Text('All-day OT date'),
                  subtitle: Text(
                    'Mark ${displayDate(data, calendarDate(s.day))} as a whole-day overtime date',
                  ),
                  value: isAllDayOt,
                  onChanged: busy || togglingDayOt
                      ? null
                      : (v) => _toggleAllDayOt(s.day, v),
                ),
              ),
            ),
          ],
          if (batch == null &&
              (totals.overtime > 0 ||
                  saved?.status != null && saved!.status != 'pending')) ...[
            const SizedBox(height: 10),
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
          ],
          if (batch != null) ...[
            const SizedBox(height: 10),
            Material(
              color: colors.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(tokens.controlRadius),
                side: BorderSide(
                  color: colors.outlineVariant,
                  width: tokens.borderWidth,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: _HoursRow(
                  'Overtime batch',
                  '${data.batchName(batch.id)} · ${OvertimeStatus.values.byName(batch.status).label}',
                  onTap: () =>
                      panel(context, _OvertimeBatchSheet(data, batch.id)),
                ),
              ),
            ),
          ],
          const SizedBox(height: 10),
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
