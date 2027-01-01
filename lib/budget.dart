part of 'screens.dart';

class BudgetScreen extends ConsumerStatefulWidget {
  final AppData data;
  const BudgetScreen({super.key, required this.data});
  @override
  ConsumerState<BudgetScreen> createState() => _BudgetScreenState();
}

class _BudgetScreenState extends ConsumerState<BudgetScreen> {
  DateTime period = DateTime(DateTime.now().year, DateTime.now().month);
  String? wallet;
  bool masked = false;
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _totalCardKey = GlobalKey();
  final ValueNotifier<double> _compactProgress = ValueNotifier<double>(0);
  double _cardTopAtOffset0 = 0;
  double _cardHeight = 0;
  bool _cardMetricsReady = false;
  late String _timelineSort; // date | amount | type
  late bool _timelineDesc;
  late bool _historyExpanded;
  bool _historyShowAll = false;
  static const int _compactHistoryLimit = 5;
  Future<void> occurrence(Projection p) => panel(
    context,
    PanelContent(
      header: PanelHeading(title: p.rule.title),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${p.day} · ${p.error == null ? money(p.amount, widget.data.currency) : 'Amount needs review'}',
          ),
          if (p.error != null) Text(p.error!),
          const SizedBox(height: 20),
          if (p.status != 'complete')
            FilledButton(
              onPressed: withFeedback(
                p.amount == 0 || p.error != null
                    ? null
                    : () async {
                        final db = ref.read(databaseProvider);
                        await guarded(
                          context,
                          () async {
                            await saveWithLocation(
                              context,
                              db,
                              () => db.recordProjection(p),
                            );
                            if (mounted) {
                              Navigator.pop(context);
                            }
                          },
                          success: 'Recorded exactly once',
                          successIcon: DataAction.saved.icon,
                        );
                      },
              ),
              child: const Text('Mark complete & record'),
            ),
          if (p.status != 'complete')
            ...['skipped', 'cancelled', 'planned'].map(
              (s) => TextButton(
                onPressed: withFeedback(() async {
                  await guarded(
                    context,
                    () async {
                      await ref
                          .read(databaseProvider)
                          .pref('status:${p.key}', s);
                      if (mounted) Navigator.pop(context);
                    },
                    success: s == 'planned'
                        ? 'Planner item reset to planned'
                        : 'Planner item marked $s',
                    successIcon: DataAction.updated.icon,
                  );
                }),
                child: Text(s == 'planned' ? 'Reset to planned' : 'Mark $s'),
              ),
            ),
          TextButton(
            onPressed: withFeedback(() => Navigator.pop(context)),
            child: const Text('Close'),
          ),
        ],
      ),
    ),
  );
  Future<void> ruleMenu(Rule r) => panel(
    context,
    PanelContent(
      header: PanelHeading(title: r.title),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OutlinedButton(
            onPressed: withFeedback(() {
              Navigator.pop(context);
              panel(context, RuleForm(data: widget.data, rule: r));
            }),
            child: const Text('Edit rule'),
          ),
          TextButton(
            onPressed: withFeedback(() async {
              final db = ref.read(databaseProvider);
              await guarded(
                context,
                () async {
                  await db
                      .into(db.rules)
                      .insert(
                        r.copyWith(
                          id: newId(),
                          title: '${r.title} copy',
                          position: widget.data.rules.length,
                        ),
                      );
                  if (mounted) {
                    Navigator.pop(context);
                  }
                },
                success: 'Planner rule duplicated',
                successIcon: DataAction.duplicated.icon,
              );
            }),
            child: const Text('Duplicate'),
          ),
          TextButton(
            onPressed: withFeedback(() async {
              if (!await confirm(
                context,
                'Delete planner rule?',
                'Its completed transactions remain in your records.',
              )) {
                return;
              }
              if (!mounted) return;
              final db = ref.read(databaseProvider);
              await guarded(
                context,
                () async {
                  await (db.delete(
                    db.rules,
                  )..where((t) => t.id.equals(r.id))).go();
                  if (mounted) Navigator.pop(context);
                },
                success: 'Planner rule deleted',
                successIcon: DataAction.deleted.icon,
              );
            }),
            child: Text(
              'Delete rule',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        ],
      ),
    ),
  );
  @override
  void initState() {
    super.initState();
    masked = widget.data.prefs['walletMasked'] == 'true';
    _historyExpanded = widget.data.prefs['financeHistoryExpanded'] != 'false';
    _timelineSort = widget.data.prefs['financeHistorySort'] ?? 'date';
    if (!const {'date', 'amount', 'type'}.contains(_timelineSort)) {
      _timelineSort = 'date';
    }
    _timelineDesc = widget.data.prefs['financeHistoryDesc'] == 'true';
    _scrollController.addListener(_updateCompactProgress);
    WidgetsBinding.instance.addPostFrameCallback((_) => _measureCard());
  }

  @override
  void didUpdateWidget(covariant BudgetScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.data.prefs['walletMasked'] !=
        widget.data.prefs['walletMasked']) {
      masked = widget.data.prefs['walletMasked'] == 'true';
    }
    if (oldWidget.data.prefs['financeHistoryExpanded'] !=
        widget.data.prefs['financeHistoryExpanded']) {
      _historyExpanded = widget.data.prefs['financeHistoryExpanded'] != 'false';
    }
    if (oldWidget.data.prefs['financeHistorySort'] !=
        widget.data.prefs['financeHistorySort']) {
      final nextSort = widget.data.prefs['financeHistorySort'] ?? 'date';
      _timelineSort = const {'date', 'amount', 'type'}.contains(nextSort)
          ? nextSort
          : 'date';
    }
    if (oldWidget.data.prefs['financeHistoryDesc'] !=
        widget.data.prefs['financeHistoryDesc']) {
      _timelineDesc = widget.data.prefs['financeHistoryDesc'] == 'true';
    }
    if (wallet != null &&
        !widget.data.walletMethods.any(
          (w) => w.toLowerCase() == wallet!.toLowerCase(),
        )) {
      wallet = null;
    }
  }

  void _measureCard() {
    if (!mounted) return;
    final ctx = _totalCardKey.currentContext;
    final box = ctx?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final top = box.localToGlobal(Offset.zero).dy;
    final offset = _scrollController.hasClients
        ? _scrollController.offset
        : 0.0;
    _cardTopAtOffset0 = top + offset;
    _cardHeight = box.size.height;
    _cardMetricsReady = _cardHeight > 0;
    _updateCompactProgress();
  }

  void _updateCompactProgress() {
    if (!mounted || !_scrollController.hasClients) return;
    if (!_cardMetricsReady) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _measureCard());
      return;
    }
    final topEdge = MediaQuery.of(context).padding.top;
    final top = _cardTopAtOffset0 - _scrollController.offset;
    final hidden = ((topEdge - top) / _cardHeight).clamp(0.0, 1.0);
    // Smoothly transform as the card becomes mostly hidden at the top (40% -> 75%).
    final progress = ((hidden - 0.4) / 0.35).clamp(0.0, 1.0);
    if ((progress - _compactProgress.value).abs() > 0.01 ||
        (progress == 0 && _compactProgress.value != 0) ||
        (progress == 1 && _compactProgress.value != 1)) {
      _compactProgress.value = progress;
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _compactProgress.dispose();
    super.dispose();
  }

  void _toggleMasked() {
    setState(() => masked = !masked);
    unawaited(
      ref
          .read(databaseProvider)
          .pref('walletMasked', '$masked')
          .catchError((Object _) {}),
    );
  }

  List<Rule> _scopedRules(AppData data) =>
      (wallet == null
              ? data.rules.where((r) => r.currency == data.currency)
              : data.rules.where(
                  (r) =>
                      r.currency == data.currency &&
                      walletMethodName(r.method) == wallet,
                ))
          .toList()
        ..sort((a, b) => a.position.compareTo(b.position));

  @override
  Widget build(BuildContext c) {
    final d = widget.data;
    final month = dayKey(period).substring(0, 7);
    final last = DateTime(period.year, period.month + 1, 0);
    final eligible = d.eligibleWalletKeys(wallet: wallet);
    final plannedForPeriod = project(d, period, last);
    final planned = plannedForPeriod
        .where(
          (p) =>
              eligible.contains(walletMethodName(p.rule.method).toLowerCase()),
        )
        .toList();
    final summary = financeMonth(d, period, wallet, planned);
    final committed = walletCommitments(plannedForPeriod);
    final timelineRows = <_TimelineItem>[];
    if (summary.opening != 0) {
      timelineRows.add(
        _TimelineItem(
          day: dayKey(DateTime(period.year, period.month, 0)),
          title: 'Balance carried over',
          detail: 'System · Carryover',
          amount: summary.opening,
          kind: 'carryover',
          planned: false,
          status: 'carryover',
        ),
      );
    }
    final seenTransfers = <String>{};
    for (final e in d.scopedEntries(wallet: wallet, month: month)) {
      if (e.kind == 'transfer_out' || e.kind == 'transfer_in') {
        final pairKey =
            AppDatabase.transferPrefix(e.occurrence) ?? e.occurrence ?? e.id;
        if (wallet == null && !seenTransfers.add(pairKey)) continue;
        final from = e.kind == 'transfer_out' ? e.method : e.category;
        final to = e.kind == 'transfer_out' ? e.category : e.method;
        timelineRows.add(
          _TimelineItem(
            day: e.day,
            recordedAt: e.recordedAt,
            title: e.note.isEmpty
                ? (wallet == null
                      ? '$from → $to'
                      : (e.kind == 'transfer_out'
                            ? 'Transfer to $to'
                            : 'Transfer from $from'))
                : e.note,
            detail: 'Transfer · $from → $to',
            amount: e.amount,
            kind: wallet == null ? 'transfer' : e.kind,
            planned: false,
            status: 'actual',
            onTap: () => panel(
              c,
              e.occurrence != null
                  ? WalletTransferSheet(
                      data: d,
                      existingOccurrence: e.occurrence,
                    )
                  : EntryForm(data: d, day: e.day, kind: 'expense', entry: e),
            ),
          ),
        );
        continue;
      }
      timelineRows.add(
        _TimelineItem(
          day: e.day,
          recordedAt: e.recordedAt,
          title: e.note.isEmpty ? e.category : e.note,
          detail: 'Actual · ${e.category} · ${e.method}',
          amount: e.amount,
          kind: e.kind,
          planned: false,
          status: 'actual',
          onTap: () =>
              panel(c, EntryForm(data: d, day: e.day, kind: e.kind, entry: e)),
        ),
      );
    }
    for (final p in planned) {
      if (p.status == 'complete') continue;
      timelineRows.add(
        _TimelineItem(
          day: p.day,
          title: p.rule.title,
          detail:
              'Expected · ${p.status} · ${p.rule.category} · ${p.rule.method}',
          amount: p.amount,
          kind: p.rule.kind,
          planned: true,
          status: p.status,
          error: p.error,
          onTap: () => occurrence(p),
        ),
      );
    }
    int typeRank(_TimelineItem it) {
      if (it.planned) return 0;
      if (it.kind == 'income' || (it.kind == 'carryover' && it.amount > 0)) {
        return 1;
      }
      if (it.kind == 'savings') return 2;
      return 3; // expense/other
    }

    timelineRows.sort((a, b) {
      int cmp;
      switch (_timelineSort) {
        case 'amount':
          cmp = a.amount.compareTo(b.amount);
          if (cmp == 0) cmp = a.day.compareTo(b.day);
          if (cmp == 0) cmp = typeRank(a).compareTo(typeRank(b));
          break;
        case 'type':
          cmp = typeRank(a).compareTo(typeRank(b));
          if (cmp == 0) cmp = a.day.compareTo(b.day);
          if (cmp == 0) cmp = a.amount.compareTo(b.amount);
          break;
        case 'date':
        default:
          cmp = a.day.compareTo(b.day);
          if (cmp == 0) cmp = (a.recordedAt ?? 0).compareTo(b.recordedAt ?? 0);
          if (cmp == 0) cmp = typeRank(a).compareTo(typeRank(b));
          if (cmp == 0) cmp = a.title.compareTo(b.title);
      }
      return _timelineDesc ? -cmp : cmp;
    });
    final accounts = walletAccounts(d, null, committed);
    final totalBalance = summary.closing;
    final tokens = Design.styleOf(c);
    return Stack(
      children: [
        PageBody(
          scrollController: _scrollController,
          children: [
            const SizedBox(height: 72),
            WalletSection(
              data: d,
              accounts: accounts,
              month: summary,
              wallet: wallet,
              committed: committed,
              maskedOverride: masked,
              onToggleMasked: _toggleMasked,
              totalCardKey: _totalCardKey,
              onPeriod: (next) =>
                  setState(() => period = DateTime(next.year, next.month)),
              onWallet: (name) => setState(() => wallet = name),
              belowMonthCard: Surface(
                padding: const EdgeInsets.all(6),
                borderRadius: BorderRadius.circular(tokens.cardRadius),
                child: Row(
                  children: [
                    Expanded(
                      child: _CompactPillButton(
                        label: 'Transfer',
                        icon: LucideIcons.arrowLeftRight,
                        tooltip: 'Transfer money',
                        accent: true,
                        onTap: () {
                          if (accounts.length < 2) {
                            toast(
                              c,
                              'Add another wallet first to transfer money.',
                              error: true,
                            );
                            return;
                          }
                          panel(
                            c,
                            WalletTransferSheet(data: d, initialFrom: wallet),
                          );
                        },
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: _CompactPillButton(
                        label: 'Plan',
                        icon: LucideIcons.calendarClock,
                        onTap: () => panel(
                          c,
                          Consumer(
                            builder: (c, ref, _) {
                              final live = ref.watch(dataProvider).value ?? d;
                              final rules = _scopedRules(live);
                              final scheme = Theme.of(c).colorScheme;
                              final sheetTokens = Design.styleOf(c);
                              final dark =
                                  Theme.of(c).brightness == Brightness.dark;
                              return PanelContent(
                                header: PanelHeading(
                                  title: wallet == null
                                      ? 'Plan'
                                      : 'Plan · $wallet',
                                  trailing: IconButton(
                                    tooltip: wallet == null
                                        ? 'Add planner rule'
                                        : 'Add planner rule for $wallet',
                                    onPressed: withFeedback(
                                      () => panel(
                                        c,
                                        RuleForm(
                                          data: live,
                                          initialMethod: wallet,
                                        ),
                                      ),
                                    ),
                                    icon: const Icon(LucideIcons.plus),
                                  ),
                                ),
                                child: rules.isEmpty
                                    ? EmptyState(
                                        wallet == null
                                            ? 'A plan starts with one rule.'
                                            : 'No rules for $wallet yet.',
                                        wallet == null
                                            ? 'Add payday savings, rent, or a daily allowance.'
                                            : 'Add a rule to reserve money from this wallet.',
                                        LucideIcons.calendarClock,
                                      )
                                    : Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          for (var i = 0; i < rules.length; i++)
                                            () {
                                              final r = rules[i];
                                              final isOut = r.kind == 'expense';
                                              final isSave =
                                                  r.kind == 'savings';
                                              final tint = isOut
                                                  ? scheme.error
                                                  : isSave
                                                  ? sheetTokens.savingsColor
                                                  : sheetTokens.positiveColor;
                                              final icon = isSave
                                                  ? LucideIcons.piggyBank
                                                  : isOut
                                                  ? LucideIcons.arrowUpRight
                                                  : LucideIcons.arrowDownLeft;
                                              return Padding(
                                                padding: EdgeInsets.only(
                                                  bottom: i == rules.length - 1
                                                      ? 0
                                                      : 8,
                                                ),
                                                child: Material(
                                                  color: scheme
                                                      .surfaceContainerLow,
                                                  shape: RoundedRectangleBorder(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          sheetTokens
                                                              .cardRadius,
                                                        ),
                                                    side: BorderSide(
                                                      color:
                                                          scheme.outlineVariant,
                                                      width: sheetTokens
                                                          .borderWidth,
                                                    ),
                                                  ),
                                                  clipBehavior: Clip.antiAlias,
                                                  child: InkWell(
                                                    onTap: withFeedback(
                                                      () => ruleMenu(r),
                                                    ),
                                                    child: Padding(
                                                      padding:
                                                          const EdgeInsets.symmetric(
                                                            horizontal: 12,
                                                            vertical: 11,
                                                          ),
                                                      child: Row(
                                                        children: [
                                                          Container(
                                                            width: 34,
                                                            height: 34,
                                                            decoration: BoxDecoration(
                                                              color: tint
                                                                  .withValues(
                                                                    alpha: dark
                                                                        ? .15
                                                                        : .10,
                                                                  ),
                                                              borderRadius:
                                                                  BorderRadius.circular(
                                                                    sheetTokens
                                                                        .controlRadius,
                                                                  ),
                                                              border: Border.all(
                                                                color: tint
                                                                    .withValues(
                                                                      alpha:
                                                                          dark
                                                                          ? .30
                                                                          : .22,
                                                                    ),
                                                                width: sheetTokens
                                                                    .borderWidth,
                                                              ),
                                                            ),
                                                            child: Icon(
                                                              icon,
                                                              size: 16,
                                                              color: tint,
                                                            ),
                                                          ),
                                                          const SizedBox(
                                                            width: 12,
                                                          ),
                                                          Expanded(
                                                            child: Column(
                                                              crossAxisAlignment:
                                                                  CrossAxisAlignment
                                                                      .start,
                                                              mainAxisSize:
                                                                  MainAxisSize
                                                                      .min,
                                                              children: [
                                                                Text(
                                                                  r.title,
                                                                  maxLines: 1,
                                                                  overflow:
                                                                      TextOverflow
                                                                          .ellipsis,
                                                                  style: const TextStyle(
                                                                    fontSize:
                                                                        14,
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w600,
                                                                  ),
                                                                ),
                                                                const SizedBox(
                                                                  height: 2,
                                                                ),
                                                                Text(
                                                                  '${r.cadence} · ${r.method} · ${r.basis == 'fixed' ? money(r.amount * r.quantity, live.currency) : '${editableMoney(r.amount, 'PHP')}% of ${r.basis} × ${r.quantity}'}',
                                                                  maxLines: 1,
                                                                  overflow:
                                                                      TextOverflow
                                                                          .ellipsis,
                                                                  style: TextStyle(
                                                                    fontFamily: 'Geist Mono',
                                                                    fontSize:
                                                                        11,
                                                                    fontFeatures:
                                                                        const [
                                                                          ui.FontFeature.tabularFigures(),
                                                                        ],
                                                                    color: scheme
                                                                        .onSurfaceVariant,
                                                                  ),
                                                                ),
                                                              ],
                                                            ),
                                                          ),
                                                          const SizedBox(
                                                            width: 8,
                                                          ),
                                                          Icon(
                                                            LucideIcons
                                                                .chevronRight,
                                                            size: 15,
                                                            color: scheme
                                                                .onSurfaceVariant,
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              );
                                            }(),
                                        ],
                                      ),
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: _CompactPillButton(
                        label: 'Analytics',
                        icon: LucideIcons.chartPie,
                        onTap: () => panel(
                          c,
                          Consumer(
                            builder: (c, ref, _) {
                              final live = ref.watch(dataProvider).value ?? d;
                              final liveMonth = dayKey(period).substring(0, 7);
                              final liveLast = DateTime(
                                period.year,
                                period.month + 1,
                                0,
                              );
                              final liveEligible = live.eligibleWalletKeys(
                                wallet: wallet,
                              );
                              final livePlanned =
                                  project(live, period, liveLast)
                                      .where(
                                        (p) => liveEligible.contains(
                                          walletMethodName(p.rule.method)
                                              .toLowerCase(),
                                        ),
                                      )
                                      .toList();
                              final liveSummary = financeMonth(
                                live,
                                period,
                                wallet,
                                livePlanned,
                              );
                              final liveBreakdown = <String, int>{};
                              for (final e
                                  in live
                                      .scopedEntries(
                                        wallet: wallet,
                                        month: liveMonth,
                                      )
                                      .where((e) => e.kind == 'expense')) {
                                liveBreakdown.update(
                                  e.category,
                                  (v) => v + e.amount,
                                  ifAbsent: () => e.amount,
                                );
                              }
                              final liveCategories =
                                  liveBreakdown.entries.toList()..sort(
                                    (a, b) => b.value.compareTo(a.value),
                                  );
                              final scheme = Theme.of(c).colorScheme;
                              final sheetTokens = Design.styleOf(c);
                              final chartColors = Design.chartOf(c);
                              return PanelContent(
                                header: PanelHeading(
                                  title: 'Analytics',
                                  trailing: _scopeTag(c),
                                ),
                                child: liveCategories.isEmpty
                                    ? EmptyState(
                                        'No spending this month.',
                                        wallet == null
                                            ? 'Expenses will show here by category.'
                                            : 'No expenses assigned to $wallet this month.',
                                        LucideIcons.chartPie,
                                      )
                                    : Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          SizedBox(
                                            height: 186,
                                            child: Semantics(
                                              label:
                                                  'Category spending total ${money(liveSummary.expenses, live.currency)} for ${wallet ?? 'all wallets'}',
                                              child: Stack(
                                                alignment: Alignment.center,
                                                children: [
                                                  PieChart(
                                                    PieChartData(
                                                      centerSpaceRadius: 54,
                                                      sectionsSpace: 3,
                                                      sections: List.generate(
                                                        liveCategories.length,
                                                        (
                                                          i,
                                                        ) => PieChartSectionData(
                                                          value:
                                                              liveCategories[i]
                                                                  .value
                                                                  .toDouble(),
                                                          color:
                                                              chartColors[i %
                                                                  chartColors
                                                                      .length],
                                                          radius: 24,
                                                          showTitle: false,
                                                        ),
                                                      ),
                                                      pieTouchData:
                                                          PieTouchData(
                                                            enabled: true,
                                                          ),
                                                    ),
                                                    duration: Motion.duration(
                                                      c,
                                                    ),
                                                  ),
                                                  ExcludeSemantics(
                                                    child: ConstrainedBox(
                                                      constraints:
                                                          const BoxConstraints(
                                                            maxWidth: 96,
                                                          ),
                                                      child: Column(
                                                        mainAxisSize:
                                                            MainAxisSize.min,
                                                        children: [
                                                          Text(
                                                            'SPENT',
                                                            style: TextStyle(
                                                              fontSize: 9,
                                                              letterSpacing:
                                                                  1.4,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w700,
                                                              color: scheme
                                                                  .onSurfaceVariant,
                                                            ),
                                                          ),
                                                          const SizedBox(
                                                            height: 3,
                                                          ),
                                                          FittedBox(
                                                            fit: BoxFit
                                                                .scaleDown,
                                                            child: Text(
                                                              money(
                                                                liveSummary
                                                                    .expenses,
                                                                live.currency,
                                                              ),
                                                              style: const TextStyle(
                                                                fontFamily: 'Geist Mono',
                                                                fontSize: 13.5,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w700,
                                                                fontFeatures: [
                                                                  ui.FontFeature.tabularFigures(),
                                                                ],
                                                              ),
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                          const SizedBox(height: 16),
                                          ...List.generate(liveCategories.length, (
                                            i,
                                          ) {
                                            final swatch =
                                                chartColors[i %
                                                    chartColors.length];
                                            final share =
                                                liveSummary.expenses <= 0
                                                ? 0.0
                                                : liveCategories[i].value /
                                                      liveSummary.expenses;
                                            return Padding(
                                              padding: EdgeInsets.only(
                                                bottom:
                                                    i ==
                                                        liveCategories.length -
                                                            1
                                                    ? 0
                                                    : 8,
                                              ),
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.fromLTRB(
                                                      12,
                                                      10,
                                                      12,
                                                      11,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: scheme
                                                      .surfaceContainerLow,
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                        sheetTokens.cardRadius,
                                                      ),
                                                  border: Border.all(
                                                    color:
                                                        scheme.outlineVariant,
                                                    width:
                                                        sheetTokens.borderWidth,
                                                  ),
                                                ),
                                                child: Column(
                                                  children: [
                                                    Row(
                                                      children: [
                                                        Container(
                                                          width: 8,
                                                          height: 8,
                                                          decoration:
                                                              BoxDecoration(
                                                                color: swatch,
                                                                shape: BoxShape
                                                                    .circle,
                                                              ),
                                                        ),
                                                        const SizedBox(
                                                          width: 10,
                                                        ),
                                                        Expanded(
                                                          child: Text(
                                                            liveCategories[i]
                                                                .key,
                                                            maxLines: 1,
                                                            overflow:
                                                                TextOverflow
                                                                    .ellipsis,
                                                            style:
                                                                const TextStyle(
                                                                  fontSize:
                                                                      13.5,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w600,
                                                                ),
                                                          ),
                                                        ),
                                                        if (liveSummary
                                                                .expenses >
                                                            0)
                                                          Padding(
                                                            padding:
                                                                const EdgeInsets.only(
                                                                  right: 8,
                                                                ),
                                                            child: Text(
                                                              '${(share * 100).round()}%',
                                                              style: TextStyle(
                                                                fontFamily: 'Geist Mono',
                                                                fontSize: 11,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w500,
                                                                fontFeatures:
                                                                    const [
                                                                      ui.FontFeature.tabularFigures(),
                                                                    ],
                                                                color: scheme
                                                                    .onSurfaceVariant,
                                                              ),
                                                            ),
                                                          ),
                                                        Text(
                                                          money(
                                                            liveCategories[i]
                                                                .value,
                                                            live.currency,
                                                          ),
                                                          style: const TextStyle(
                                                            fontFamily:
                                                                'Geist Mono',
                                                            fontSize: 12.5,
                                                            fontWeight:
                                                                FontWeight.w600,
                                                            fontFeatures: [
                                                              ui.FontFeature.tabularFigures(),
                                                            ],
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                    const SizedBox(height: 8),
                                                    ClipRRect(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            999,
                                                          ),
                                                      child: LinearProgressIndicator(
                                                        value: share,
                                                        minHeight: 4,
                                                        color: swatch,
                                                        backgroundColor: scheme
                                                            .surfaceContainerHighest,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            );
                                          }),
                                        ],
                                      ),
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: _CompactPillButton(
                        label: 'Savings',
                        icon: LucideIcons.piggyBank,
                        onTap: () {
                          var localWallet = wallet;
                          panel(
                            c,
                            StatefulBuilder(
                              builder: (sheetCtx, setSheet) => Consumer(
                                builder: (sheetCtx, ref, _) {
                                  final live =
                                      ref.watch(dataProvider).value ?? d;
                                  final scheme = Theme.of(sheetCtx).colorScheme;
                                  final sheetTokens = Design.styleOf(sheetCtx);
                                  final liveEligibleAll = live
                                      .eligibleWalletKeys();
                                  final liveGoal =
                                      int.tryParse(
                                        live.prefs['savingsGoal:${live.currency}'] ??
                                            '',
                                      ) ??
                                      0;
                                  final liveSaved = live
                                      .scopedEntries(wallet: localWallet)
                                      .where((e) => e.kind == 'savings')
                                      .fold(0, (sum, e) => sum + e.amount);
                                  final liveSavingsEntries =
                                      live.savingsByWallet.entries
                                          .where(
                                            (e) => liveEligibleAll.contains(
                                              e.key.toLowerCase(),
                                            ),
                                          )
                                          .toList()
                                        ..sort(
                                          (a, b) => b.value.compareTo(a.value),
                                        );
                                  return PanelContent(
                                    header: PanelHeading(
                                      title: 'Savings',
                                      trailing: IconButton(
                                        tooltip: 'Set savings goal',
                                        onPressed: withFeedback(
                                          () => savingsGoal(sheetCtx),
                                        ),
                                        icon: const Icon(
                                          LucideIcons.pencilLine,
                                          size: 18,
                                        ),
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.all(16),
                                          decoration: BoxDecoration(
                                            color: scheme.surfaceContainerLow,
                                            borderRadius: BorderRadius.circular(
                                              sheetTokens.cardRadius,
                                            ),
                                            border: Border.all(
                                              color: scheme.outlineVariant,
                                              width: sheetTokens.borderWidth,
                                            ),
                                          ),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                children: [
                                                  Container(
                                                    width: 6,
                                                    height: 6,
                                                    decoration: BoxDecoration(
                                                      color: sheetTokens
                                                          .savingsColor,
                                                      shape: BoxShape.circle,
                                                    ),
                                                  ),
                                                  const SizedBox(width: 6),
                                                  Expanded(
                                                    child: Text(
                                                      localWallet == null
                                                          ? 'SAVED · ALL WALLETS'
                                                          : 'SAVED · ${localWallet!.toUpperCase()}',
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: TextStyle(
                                                        fontSize: 10,
                                                        letterSpacing: 1.6,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color: scheme
                                                            .onSurfaceVariant,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 8),
                                              NumberValue(
                                                money(liveSaved, live.currency),
                                                size: 28,
                                              ),
                                              const SizedBox(height: 12),
                                              ClipRRect(
                                                borderRadius:
                                                    BorderRadius.circular(999),
                                                child: LinearProgressIndicator(
                                                  value: liveGoal <= 0
                                                      ? 0
                                                      : (liveSaved / liveGoal)
                                                            .clamp(0, 1),
                                                  minHeight: 6,
                                                  color:
                                                      sheetTokens.savingsColor,
                                                  backgroundColor: scheme
                                                      .surfaceContainerHighest,
                                                ),
                                              ),
                                              const SizedBox(height: 10),
                                              Text(
                                                liveGoal <= 0
                                                    ? 'Set a goal to see your progress.'
                                                    : 'of ${money(liveGoal, live.currency)} · ${math.min(100, (liveSaved * 100 / liveGoal).round())}% saved${localWallet == null ? '' : ' from this wallet'}',
                                                style: const TextStyle(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w500,
                                                ),
                                              ),
                                              if (liveGoal > 0 &&
                                                  localWallet != null) ...[
                                                const SizedBox(height: 3),
                                                Text(
                                                  'The goal is shared across all wallets.',
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    color:
                                                        scheme.onSurfaceVariant,
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                        ),
                                        if (liveSavingsEntries.isNotEmpty) ...[
                                          const SizedBox(height: 16),
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  'BY WALLET',
                                                  style: TextStyle(
                                                    fontSize: 10,
                                                    letterSpacing: 1.6,
                                                    fontWeight: FontWeight.w700,
                                                    color:
                                                        scheme.onSurfaceVariant,
                                                  ),
                                                ),
                                              ),
                                              if (localWallet != null)
                                                TextButton(
                                                  onPressed: withFeedback(() {
                                                    setState(
                                                      () => wallet = null,
                                                    );
                                                    setSheet(
                                                      () => localWallet = null,
                                                    );
                                                  }),
                                                  child: const Text(
                                                    'All wallets',
                                                  ),
                                                ),
                                            ],
                                          ),
                                          const SizedBox(height: 6),
                                          for (
                                            var i = 0;
                                            i < liveSavingsEntries.length;
                                            i++
                                          )
                                            () {
                                              final entry =
                                                  liveSavingsEntries[i];
                                              final active =
                                                  localWallet == entry.key;
                                              return Padding(
                                                padding: EdgeInsets.only(
                                                  bottom:
                                                      i ==
                                                          liveSavingsEntries
                                                                  .length -
                                                              1
                                                      ? 0
                                                      : 8,
                                                ),
                                                child: Material(
                                                  color: active
                                                      ? scheme.primaryContainer
                                                      : scheme
                                                            .surfaceContainerLow,
                                                  shape: RoundedRectangleBorder(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          sheetTokens
                                                              .cardRadius,
                                                        ),
                                                    side: BorderSide(
                                                      color: active
                                                          ? scheme.primary
                                                                .withValues(
                                                                  alpha: .65,
                                                                )
                                                          : scheme
                                                                .outlineVariant,
                                                      width: sheetTokens
                                                          .borderWidth,
                                                    ),
                                                  ),
                                                  clipBehavior: Clip.antiAlias,
                                                  child: InkWell(
                                                    onTap: withFeedback(() {
                                                      final next = active
                                                          ? null
                                                          : entry.key;
                                                      setState(
                                                        () => wallet = next,
                                                      );
                                                      setSheet(
                                                        () =>
                                                            localWallet = next,
                                                      );
                                                    }),
                                                    child: Padding(
                                                      padding:
                                                          const EdgeInsets.symmetric(
                                                            horizontal: 14,
                                                            vertical: 11,
                                                          ),
                                                      child: Row(
                                                        children: [
                                                          Expanded(
                                                            child: Column(
                                                              crossAxisAlignment:
                                                                  CrossAxisAlignment
                                                                      .start,
                                                              mainAxisSize:
                                                                  MainAxisSize
                                                                      .min,
                                                              children: [
                                                                Text(
                                                                  entry.key,
                                                                  maxLines: 1,
                                                                  overflow:
                                                                      TextOverflow
                                                                          .ellipsis,
                                                                  style: TextStyle(
                                                                    fontSize:
                                                                        13.5,
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w600,
                                                                    color:
                                                                        active
                                                                        ? scheme
                                                                              .onPrimaryContainer
                                                                        : scheme
                                                                              .onSurface,
                                                                  ),
                                                                ),
                                                                const SizedBox(
                                                                  height: 2,
                                                                ),
                                                                Text(
                                                                  liveGoal <= 0
                                                                      ? 'Saved'
                                                                      : '${math.min(100, (entry.value * 100 / liveGoal).round())}% of the shared goal',
                                                                  style: TextStyle(
                                                                    fontSize:
                                                                        11,
                                                                    color:
                                                                        active
                                                                        ? scheme.onPrimaryContainer.withValues(
                                                                            alpha:
                                                                                .82,
                                                                          )
                                                                        : scheme
                                                                              .onSurfaceVariant,
                                                                  ),
                                                                ),
                                                              ],
                                                            ),
                                                          ),
                                                          const SizedBox(
                                                            width: 10,
                                                          ),
                                                          Text(
                                                            money(
                                                              entry.value,
                                                              live.currency,
                                                            ),
                                                            style: TextStyle(
                                                              fontFamily:
                                                                  'Geist Mono',
                                                              fontSize: 12.5,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w600,
                                                              fontFeatures: const [
                                                                ui.FontFeature.tabularFigures(),
                                                              ],
                                                              color: active
                                                                  ? scheme
                                                                        .onPrimaryContainer
                                                                  : sheetTokens
                                                                        .savingsColor,
                                                            ),
                                                          ),
                                                          if (active) ...[
                                                            const SizedBox(
                                                              width: 8,
                                                            ),
                                                            Icon(
                                                              LucideIcons.check,
                                                              size: 16,
                                                              color: scheme
                                                                  .onPrimaryContainer,
                                                            ),
                                                          ],
                                                        ],
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              );
                                            }(),
                                        ],
                                      ],
                                    ),
                                  );
                                },
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            SectionHeading(
              'History',
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _scopeTag(c),
                  if (_historyExpanded) ...[
                    const SizedBox(width: 4),
                    Builder(
                      builder: (anchor) => IconButton(
                        tooltip: 'Sort',
                        visualDensity: VisualDensity.compact,
                        onPressed: withFeedback(() async {
                          final current =
                              '${_timelineSort}_${_timelineDesc ? 'desc' : 'asc'}';
                          final value = await showChoiceMenu<String>(
                            anchor,
                            choices: const {
                              'date_asc': 'Date (oldest first)',
                              'date_desc': 'Date (newest first)',
                              'amount_asc': 'Amount (low to high)',
                              'amount_desc': 'Amount (high to low)',
                              'type_asc': 'Type',
                              'type_desc': 'Type (reverse)',
                            },
                            selected: current,
                          );
                          if (value == null) return;
                          final parts = value.split('_');
                          setState(() {
                            _timelineSort = parts[0];
                            _timelineDesc = parts[1] == 'desc';
                          });
                          final db = ref.read(databaseProvider);
                          unawaited(
                            db
                                .pref('financeHistorySort', _timelineSort)
                                .catchError((Object _) {}),
                          );
                          unawaited(
                            db
                                .pref('financeHistoryDesc', '$_timelineDesc')
                                .catchError((Object _) {}),
                          );
                        }),
                        icon: Icon(
                          _timelineDesc
                              ? LucideIcons.arrowDownWideNarrow
                              : LucideIcons.arrowUpNarrowWide,
                          size: 16,
                        ),
                      ),
                    ),
                  ],
                  IconButton(
                    tooltip: _historyExpanded ? 'Minimize' : 'Expand',
                    visualDensity: VisualDensity.compact,
                    onPressed: withFeedback(() {
                      setState(() => _historyExpanded = !_historyExpanded);
                      unawaited(
                        ref
                            .read(databaseProvider)
                            .pref('financeHistoryExpanded', '$_historyExpanded')
                            .catchError((Object _) {}),
                      );
                    }),
                    icon: Icon(
                      _historyExpanded
                          ? LucideIcons.chevronUp
                          : LucideIcons.chevronDown,
                      size: 18,
                    ),
                  ),
                ],
              ),
            ),
            if (_historyExpanded)
              (timelineRows.isEmpty
                  ? Surface(
                      child: EmptyState(
                        'A clean slate.',
                        wallet == null
                            ? 'Add a transaction or a planner rule.'
                            : 'No activity for $wallet this month.',
                        LucideIcons.wallet,
                      ),
                    )
                  : Surface(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      child: Column(
                        children: [
                          for (
                            var i = 0;
                            i <
                                (_historyShowAll
                                    ? timelineRows.length
                                    : timelineRows.length.clamp(
                                        0,
                                        _compactHistoryLimit,
                                      ));
                            i++
                          ) ...[
                            _TimelineRow(
                              item: timelineRows[i],
                              currency: d.currency,
                              clockFormat: d.prefs['clockFormat'] ?? '24',
                              showDay: true,
                              masked: masked,
                            ),
                            if (i !=
                                (_historyShowAll
                                        ? timelineRows.length
                                        : timelineRows.length.clamp(
                                            0,
                                            _compactHistoryLimit,
                                          )) -
                                    1)
                              Divider(
                                height: 1,
                                color: Theme.of(c).colorScheme.outlineVariant
                                    .withValues(
                                      alpha:
                                          Theme.of(c).brightness ==
                                              Brightness.dark
                                          ? .75
                                          : .85,
                                    ),
                              ),
                          ],
                          if (timelineRows.length > _compactHistoryLimit) ...[
                            Divider(
                              height: 1,
                              color: Theme.of(c).colorScheme.outlineVariant
                                  .withValues(
                                    alpha:
                                        Theme.of(c).brightness ==
                                            Brightness.dark
                                        ? .75
                                        : .85,
                                  ),
                            ),
                            InkWell(
                              borderRadius: BorderRadius.circular(
                                tokens.controlRadius,
                              ),
                              onTap: withFeedback(
                                () => setState(
                                  () => _historyShowAll = !_historyShowAll,
                                ),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 11,
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      _historyShowAll
                                          ? 'Show less'
                                          : 'Show more (${timelineRows.length - _compactHistoryLimit} more)',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: Theme.of(c).colorScheme.primary,
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    Icon(
                                      _historyShowAll
                                          ? LucideIcons.chevronUp
                                          : LucideIcons.chevronDown,
                                      size: 14,
                                      color: Theme.of(c).colorScheme.primary,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    )),
          ],
        ),
        Positioned(
          top: 16,
          left: 72,
          right: 72,
          height: 48,
          child: ValueListenableBuilder<double>(
            valueListenable: _compactProgress,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: tokens.heroAccent,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 68),
                  child: Text(
                    wallet == null ? 'AVAILABLE' : wallet!.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: tokens.heroMuted,
                      fontSize: 8.5,
                      letterSpacing: 1.0,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        masked
                            ? walletMaskedAmount(d.currency)
                            : money(totalBalance, d.currency),
                        style: TextStyle(
                          color: tokens.heroForeground,
                          fontFamily: 'Geist Mono',
                          fontSize: 15,
                          height: 1,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -.3,
                          fontFeatures: const [ui.FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ),
                ),
                Semantics(
                  button: true,
                  label: masked ? 'Show amounts' : 'Hide amounts',
                  child: IconButton(
                    tooltip: masked ? 'Show amounts' : 'Hide amounts',
                    onPressed: withFeedback(_toggleMasked),
                    visualDensity: VisualDensity.compact,
                    style: IconButton.styleFrom(
                      minimumSize: const Size(32, 32),
                      maximumSize: const Size(32, 32),
                      padding: EdgeInsets.zero,
                      backgroundColor: tokens.heroForeground.withValues(
                        alpha: .08,
                      ),
                      foregroundColor: tokens.heroForeground,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          tokens.controlRadius,
                        ),
                        side: BorderSide(
                          color: tokens.heroBorder,
                          width: tokens.borderWidth,
                        ),
                      ),
                    ),
                    icon: Icon(
                      masked ? LucideIcons.eyeOff : LucideIcons.eye,
                      size: 14,
                    ),
                  ),
                ),
              ],
            ),
            builder: (context, progress, child) {
              final reduce =
                  MediaQuery.maybeOf(context)?.disableAnimations ?? false;
              final t = reduce ? (progress >= 0.5 ? 1.0 : 0.0) : progress;
              final curved = Curves.easeOutCubic.transform(t);
              final dark = Theme.of(context).brightness == Brightness.dark;
              final pillTokens = Design.styleOf(context);
              return IgnorePointer(
                ignoring: t <= 0.01,
                child: Opacity(
                  opacity: curved,
                  child: Transform.translate(
                    offset: Offset(0, (1 - curved) * -8),
                    child: Transform.scale(
                      scale: 0.97 + (0.03 * curved),
                      alignment: Alignment.topCenter,
                      child: RepaintBoundary(
                        child: Container(
                          height: 48,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: pillTokens.heroStart,
                            borderRadius: BorderRadius.circular(
                              pillTokens.navRadius,
                            ),
                            border: Border.all(
                              color: pillTokens.heroBorder,
                              width: pillTokens.borderWidth,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(
                                  alpha: (dark ? 0.42 : 0.20) * curved,
                                ),
                                blurRadius: 16,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: child,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _scopeTag(BuildContext c) {
    final scheme = Theme.of(c).colorScheme;
    final tokens = Design.styleOf(c);
    final scoped = wallet != null;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 132),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: scoped ? scheme.primaryContainer : scheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(tokens.controlRadius),
          border: Border.all(
            color: scoped
                ? scheme.primary.withValues(alpha: .35)
                : scheme.outlineVariant,
            width: tokens.borderWidth,
          ),
        ),
        child: Text(
          wallet ?? 'All wallets',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: scoped ? scheme.onPrimaryContainer : scheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }

  Future<void> savingsGoal(BuildContext c) async {
    final field = TextEditingController(
      text: editableMoney(
        int.tryParse(
              widget.data.prefs['savingsGoal:${widget.data.currency}'] ?? '',
            ) ??
            0,
        widget.data.currency,
      ),
    );
    await panel(
      c,
      StatefulBuilder(
        builder: (c, setLocal) {
          return PanelContent(
            header: PanelHeading(title: 'Savings goal'),
            footer: AppButton(
              label: 'Save goal',
              onPressed: () async {
                try {
                  final amount = parseMoney(field.text, widget.data.currency);
                  await ref
                      .read(databaseProvider)
                      .pref('savingsGoal:${widget.data.currency}', amount);
                  if (c.mounted) {
                    dataToast(c, 'Savings goal', DataAction.saved);
                    Navigator.pop(c);
                  }
                } catch (e) {
                  if (c.mounted) {
                    toast(
                      c,
                      e is FormatException
                          ? e.message
                          : 'Could not save goal. Try again.',
                      error: true,
                    );
                  }
                }
              },
            ),
            child: TextField(
              controller: field,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: 'Goal · ${widget.data.currency}',
              ),
            ),
          );
        },
      ),
    );
    field.dispose();
  }
}

class _TimelineItem {
  final String day;
  final int? recordedAt;
  final String title;
  final String detail;
  final int amount;
  final String kind;
  final bool planned;
  final String status;
  final String? error;
  final VoidCallback? onTap;
  const _TimelineItem({
    required this.day,
    this.recordedAt,
    required this.title,
    required this.detail,
    required this.amount,
    required this.kind,
    required this.planned,
    required this.status,
    this.onTap,
    this.error,
  });
}

class _TimelineRow extends StatelessWidget {
  final _TimelineItem item;
  final String currency;
  final String clockFormat;
  final bool showDay;
  final bool masked;
  const _TimelineRow({
    required this.item,
    required this.currency,
    this.clockFormat = '24',
    this.showDay = false,
    this.masked = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tokens = Design.styleOf(context);
    final plannedBlue = tokens.savingsColor;
    final isCarryover = item.kind == 'carryover';
    final isIncome = item.kind == 'income' || item.kind == 'transfer_in';
    final isExpense = item.kind == 'expense' || item.kind == 'transfer_out';
    final isSavings = item.kind == 'savings';
    final isTransfer = item.kind == 'transfer';
    final Color amountColor;
    final String sign;
    if (isCarryover) {
      if (item.amount > 0) {
        amountColor = tokens.positiveColor;
        sign = '+';
      } else if (item.amount < 0) {
        amountColor = scheme.error;
        sign = '';
      } else {
        amountColor = scheme.onSurface;
        sign = '';
      }
    } else if (isTransfer) {
      amountColor = scheme.onSurfaceVariant;
      sign = '';
    } else if (isIncome) {
      amountColor = tokens.positiveColor;
      sign = '+';
    } else if (isExpense) {
      amountColor = scheme.error;
      sign = '−';
    } else if (isSavings) {
      amountColor = tokens.savingsColor;
      sign = '−';
    } else {
      amountColor = scheme.onSurface;
      sign = '';
    }
    final amountText = item.error != null
        ? 'Needs review'
        : masked
        ? walletMaskedAmount(currency)
        : '$sign${money(item.amount, currency)}';
    final IconData badgeIcon;
    final Color badgeColor;
    if (item.planned) {
      badgeIcon = LucideIcons.calendarClock;
      badgeColor = plannedBlue;
    } else if (isCarryover) {
      if (item.amount > 0) {
        badgeIcon = LucideIcons.arrowDownLeft;
        badgeColor = tokens.positiveColor;
      } else if (item.amount < 0) {
        badgeIcon = LucideIcons.arrowUpRight;
        badgeColor = scheme.error;
      } else {
        badgeIcon = LucideIcons.cornerDownRight;
        badgeColor = scheme.onSurfaceVariant;
      }
    } else if (isTransfer) {
      badgeIcon = LucideIcons.arrowLeftRight;
      badgeColor = scheme.onSurfaceVariant;
    } else if (isSavings) {
      badgeIcon = LucideIcons.piggyBank;
      badgeColor = tokens.savingsColor;
    } else if (isIncome) {
      badgeIcon = LucideIcons.arrowDownLeft;
      badgeColor = tokens.positiveColor;
    } else {
      badgeIcon = LucideIcons.arrowUpRight;
      badgeColor = scheme.error;
    }
    return InkWell(
      borderRadius: BorderRadius.circular(tokens.controlRadius),
      onTap: item.onTap == null ? null : withFeedback(item.onTap!),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 9),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      if (item.planned) ...[
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: plannedBlue,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                      ],
                      Expanded(
                        child: Text(
                          item.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            letterSpacing: -0.15,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    () {
                      final timePart = item.recordedAt == null
                          ? null
                          : DateFormat(clockFormat == '12' ? 'h:mm a' : 'HH:mm')
                                .format(
                                  DateTime.fromMillisecondsSinceEpoch(
                                    item.recordedAt!,
                                  ),
                                );
                      if (showDay) {
                        return timePart == null
                            ? '${item.day} · ${item.detail}'
                            : '${item.day} · $timePart · ${item.detail}';
                      }
                      return timePart == null
                          ? item.detail
                          : '$timePart · ${item.detail}';
                    }(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  amountText,
                  style: TextStyle(
                    fontFamily: 'Geist Mono',
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.3,
                    fontFeatures: const [ui.FontFeature.tabularFigures()],
                    color: item.error != null
                        ? scheme.onSurfaceVariant
                        : amountColor,
                  ),
                ),
                const SizedBox(width: 5),
                Icon(badgeIcon, size: 13, color: badgeColor),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CompactPillButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final String? tooltip;
  final bool accent;
  final VoidCallback onTap;
  const _CompactPillButton({
    required this.label,
    required this.icon,
    this.tooltip,
    this.accent = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final tokens = Design.styleOf(context);
    final fg = accent ? colors.onPrimaryContainer : colors.onSurface;
    final radius = (tokens.cardRadius - 6).clamp(6.0, 18.0).toDouble();
    final button = Material(
      color: accent
          ? colors.primaryContainer.withValues(alpha: dark ? .70 : .90)
          : colors.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius),
        side: BorderSide(
          color: accent
              ? colors.primary.withValues(alpha: dark ? .42 : .30)
              : colors.outlineVariant.withValues(alpha: dark ? .80 : .90),
          width: tokens.borderWidth,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: withFeedback(onTap),
        borderRadius: BorderRadius.circular(radius),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 17, color: fg),
                const SizedBox(height: 5),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.1,
                      color: fg,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return tooltip == null ? button : Tooltip(message: tooltip!, child: button);
  }
}
