part of 'screens.dart';

Future<bool> deleteActivityLog(
  BuildContext context,
  AppDatabase db,
  String id,
) async {
  var deleted = false;
  await guarded(context, () async {
    deleted = await db.deleteActivityLog(id) > 0;
    if (deleted && context.mounted) {
      dataToast(context, 'Log', DataAction.deleted);
    }
  });
  return deleted;
}

/// Shared deletion action, including pending state and duplicate-tap protection.
class LogDeleteButton extends StatefulWidget {
  final Future<bool> Function() onDelete;
  const LogDeleteButton({super.key, required this.onDelete});
  @override
  State<LogDeleteButton> createState() => _LogDeleteButtonState();
}

class _LogDeleteButtonState extends State<LogDeleteButton> {
  bool active = false, busy = false;
  Future<void> remove() async {
    if (active) return;
    setState(() => active = true);
    try {
      if (!await confirm(
            context,
            'Delete this log?',
            'This log and its map marker will be permanently removed. Its session or Finance record will be kept.',
          ) ||
          !mounted) {
        return;
      }
      setState(() => busy = true);
      await widget.onDelete();
    } finally {
      if (mounted) {
        setState(() {
          active = false;
          busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AppIconAction(
    icon: LucideIcons.trash2,
    tooltip: 'Delete log',
    destructive: true,
    busy: busy,
    onPressed: active ? null : remove,
  );
}

class LogsSheet extends ConsumerStatefulWidget {
  const LogsSheet({super.key});
  @override
  ConsumerState<LogsSheet> createState() => _LogsSheetState();
}

class _LogsSheetState extends ConsumerState<LogsSheet> {
  List<Map<String, dynamic>> lastEvents = [];
  String filter = 'All';
  late Stream<List<Map<String, dynamic>>> stream = ref
      .read(databaseProvider)
      .watchActivityLogs();

  bool _matchesFilter(Map<String, dynamic> event) {
    if (filter == 'All') return true;
    final action = (event['action'] as String? ?? '').toLowerCase();
    final title = (event['title'] as String? ?? '').toLowerCase();
    return switch (filter) {
      'Sessions' =>
        action.contains('session') ||
            action.contains('clock') ||
            title.contains('session') ||
            title.contains('clock'),
      'Finance' =>
        action.contains('entry') ||
            action.contains('purchase') ||
            action.contains('rule') ||
            title.contains('purchased') ||
            title.contains('expense') ||
            title.contains('income'),
      'Locations' =>
        action.contains('location') ||
            title.contains('visited') ||
            title.contains('stayed'),
      _ => true,
    };
  }

  Future<void> toggle(BuildContext context, WidgetRef ref, bool value) async {
    ActionFeedback.tap();
    await guarded(
      context,
      () async {
        await ref.read(databaseProvider).pref('activityLogging', value);
        await AutomationSync.configure(
          await ref.read(databaseProvider).readAll(),
        );
      },
      success: 'Activity logging ${value ? 'enabled' : 'disabled'}',
      successIcon: value ? DataAction.enabled.icon : DataAction.disabled.icon,
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(dataProvider).value;
    return PanelContent(
      header: PanelHeading(
        title: 'Activity logs',
        trailing: IconButton(
          tooltip: 'Close',
          onPressed: withFeedback(() => Navigator.pop(context)),
          icon: const Icon(LucideIcons.x, size: 18),
        ),
      ),
      scrollable: true,
      child: data == null ? const SkeletonList() : logs(context, ref, data),
    );
  }

  Widget logs(
    BuildContext c,
    WidgetRef ref,
    AppData data,
  ) => StreamBuilder<List<Map<String, dynamic>>>(
    stream: stream,
    builder: (c, snapshot) {
      if (snapshot.hasData) lastEvents = snapshot.data!;
      final events = lastEvents.where(_matchesFilter).toList();
      return ListView(
        padding: const EdgeInsets.fromLTRB(0, 4, 0, 20),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Activity logging'),
              subtitle: const Text(
                'Store actions and location snapshots locally',
              ),
              value: data.prefs['activityLogging'] == 'true',
              onChanged: (v) => toggle(c, ref, v),
            ),
          ),
          if (lastEvents.isNotEmpty) ...[
            const SizedBox(height: 6),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  for (final label in const [
                    'All',
                    'Sessions',
                    'Finance',
                    'Locations',
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(label),
                        selected: filter == label,
                        onSelected: (_) => setState(() => filter = label),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Divider(
              height: 1,
              thickness: Design.styleOf(c).borderWidth,
              indent: 16,
              endIndent: 16,
              color: Theme.of(c).colorScheme.outlineVariant.withValues(
                alpha: Theme.of(c).brightness == Brightness.dark ? .70 : .80,
              ),
            ),
          ],
          if (snapshot.hasError) ...[
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Text(
                'Could not load activity logs. Your saved records are retained.',
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: AppButton(
                label: 'Retry',
                onPressed: () => setState(
                  () => stream = ref.read(databaseProvider).watchActivityLogs(),
                ),
              ),
            ),
          ],
          if (!snapshot.hasData && !snapshot.hasError)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: SkeletonList(scrollable: false),
            ),
          if (snapshot.hasData && !snapshot.hasError && events.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: EmptyState(
                'No activity yet',
                'Enable logging to record new actions.',
                LucideIcons.activity,
              ),
            ),
          for (var i = 0; i < events.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                thickness: Design.styleOf(c).borderWidth,
                indent: 16,
                endIndent: 16,
                color: Theme.of(c).colorScheme.outlineVariant.withValues(
                  alpha: Theme.of(c).brightness == Brightness.dark ? .70 : .80,
                ),
              ),
            LogRow(
              key: ValueKey('activity-log-${events[i]['id']}'),
              flat: true,
              details: logDetails(events[i]),
              action: LogDeleteButton(
                onDelete: () => deleteActivityLog(
                  context,
                  ref.read(databaseProvider),
                  events[i]['id'] as String,
                ),
              ),
              title: events[i]['title'] as String,
              dateTime: DateFormat('d MMM yyyy, HH:mm').format(
                DateTime.fromMillisecondsSinceEpoch(events[i]['time'] as int),
              ),
            ),
          ],
        ],
      );
    },
  );
}
