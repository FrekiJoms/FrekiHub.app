part of 'screens.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  final AppData data;
  const SettingsScreen({super.key, required this.data});
  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool busy = false;
  String? busyAction;
  Offset themeOrigin = const Offset(160, 230);
  AppVersionInfo? appVersion;

  @override
  void initState() {
    super.initState();
    unawaited(_loadVersion());
  }

  Future<void> _loadVersion() async {
    final v = await AppUpdater.currentVersion();
    if (mounted && v != null) setState(() => appVersion = v);
  }

  Future<void> _checkUpdates() async {
    if (busy) return;
    final url = AppUpdater.configuredUrl;
    if (url.isEmpty) {
      toast(context, 'No update source configured in this build.');
      return;
    }
    setState(() {
      busy = true;
      busyAction = 'update';
    });
    await guarded(context, () async {
      final current =
          appVersion ??
          await AppUpdater.currentVersion() ??
          const AppVersionInfo(versionName: '1.10.1', versionCode: 20);
      final AppUpdateInfo? info;
      try {
        info = await AppUpdater.check(url);
      } on TimeoutException {
        throw StateError('Update check timed out. Try again.');
      } on SocketException {
        throw StateError(
          'Could not reach update server. Check your connection.',
        );
      } on HttpException catch (e) {
        throw StateError(
          e.message.contains('404')
              ? 'No published update release found.'
              : e.message,
        );
      }
      if (!mounted) return;
      if (info != null && info.versionCode > current.versionCode) {
        await AppUpdater.showUpdateSheet(context, info, current: current);
      } else {
        toast(context, 'You are on the latest version (${current.label}).');
      }
    });
    if (mounted) {
      setState(() {
        busy = false;
        busyAction = null;
      });
    }
  }

  Future<void> changeTheme(String mode) async {
    ActionFeedback.tap(transition: true);
    await guarded(
      context,
      () => ThemeReveal.change(
        context,
        themeOrigin,
        () => ref.read(databaseProvider).pref('theme', mode),
      ),
      success: 'Theme updated',
      successIcon: DataAction.updated.icon,
    );
  }

  Future<void> changeUiStyle(UiStyle next) async {
    ActionFeedback.tap(transition: true);
    await guarded(
      context,
      () => ThemeReveal.change(
        context,
        themeOrigin,
        () => ref.read(databaseProvider).pref('uiStyle', next.id),
      ),
      success: 'Interface style updated',
      successIcon: DataAction.updated.icon,
    );
  }

  Future<void> changeUiDensity(UiDensity next) async {
    ActionFeedback.tap(transition: true);
    await guarded(
      context,
      () => ThemeReveal.change(
        context,
        themeOrigin,
        () => ref.read(databaseProvider).pref('uiDensity', next.id),
      ),
      success: 'Layout density updated',
      successIcon: DataAction.updated.icon,
    );
  }

  Future<void> manage(String key, List<String> initial) =>
      panel(context, _ManageList(setting: key, initial: initial));
  Future<void> overlayPermission() => guarded(context, () async {
    await PermissionHints.request<void>(
      context,
      'overlayPermission',
      manage: true,
    );
  });
  Future<void> notificationSounds() async {
    final category = await panel<String>(
      context,
      const _ChoiceSheet(
        title: 'Notification sounds',
        selected: '',
        values: ['Reminders', 'Saved transactions', 'Running sessions'],
      ),
    );
    if (category == null || !mounted) return;
    const categories = {
      'Reminders': 'reminders',
      'Saved transactions': 'transactions',
      'Running sessions': 'sessions',
    };
    await guarded(context, () async {
      await NativeSession.channel.invokeMethod(
        'notificationSoundSettings',
        categories[category],
      );
    });
  }

  Future<void> backup() async {
    final selected = await panel<Set<BackupDomain>>(
      context,
      _ExportOptionsSheet(data: widget.data),
    );
    if (selected == null || selected.isEmpty || !mounted) return;
    setState(() {
      busy = true;
      busyAction = 'backup';
    });
    final isFull = selected.length == BackupDomain.values.length;
    final suffix = isFull
        ? ''
        : (selected.length == 1 ? '-${selected.single.id}' : '-custom');
    final label = isFull
        ? 'Backup'
        : (selected.length == 1 ? selected.single.label : 'Custom backup');
    await guarded(context, () async {
      final source = await ref.read(databaseProvider).backup(domains: selected);
      final directory = await getTemporaryDirectory();
      final file = File(
        '${directory.path}/frekihub$suffix-${dayKey(DateTime.now())}.json',
      );
      await file.writeAsString(source, flush: true);
      if (!mounted) {
        return;
      }
      final render = context.findRenderObject() as RenderBox;
      final result = await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path)],
          subject: 'FrekiHub $label',
          sharePositionOrigin: render.localToGlobal(Offset.zero) & render.size,
        ),
      );
      if (mounted && result.status == ShareResultStatus.success) {
        dataToast(context, label, DataAction.exported);
      } else if (mounted && result.status == ShareResultStatus.unavailable) {
        toast(context, '$label prepared', icon: DataAction.exported.icon);
      }
      try {
        if (await file.exists()) await file.delete();
      } catch (_) {}
      unawaited(cleanAppStorageCache(ref.read(databaseProvider)));
    });
    if (mounted) {
      setState(() {
        busy = false;
        busyAction = null;
      });
    }
  }

  Future<void> clearCache() async {
    if (busy) return;
    setState(() {
      busy = true;
      busyAction = 'cache';
    });
    await guarded(
      context,
      () => cleanAppStorageCache(
        ref.read(databaseProvider),
        clearMemoryCaches: true,
      ),
      success: 'Cache cleared',
      successIcon: DataAction.deleted.icon,
    );
    if (mounted) {
      setState(() {
        busy = false;
        busyAction = null;
      });
    }
  }

  Future<void> restore() async {
    if (busy) return;
    setState(() {
      busy = true;
      busyAction = 'restore';
    });
    List<PlatformFile> picked = [];
    String? decoded;
    BackupSummary? summary;
    await guarded(context, () async {
      picked = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
      );
      if (picked.isEmpty) return;
      final file = picked.single;
      if ((await file.length() ?? 0) > maxBackupBytes) {
        throw const FormatException(
          'Backup exceeds the supported 128 MB limit.',
        );
      }
      final bytes = await file.readAsBytes();
      if (bytes.length > maxBackupBytes) {
        throw const FormatException(
          'Backup exceeds the supported 128 MB limit.',
        );
      }
      decoded = utf8.decode(bytes);
      summary = await ref.read(databaseProvider).inspectBackup(decoded!);
    });
    if (mounted) setState(() => busy = false);
    if (picked.isEmpty || decoded == null || summary == null || !mounted) {
      return;
    }
    final title = summary!.isFull
        ? 'Replace data with this backup?'
        : 'Restore partial backup?';
    final message = summary!.isFull
        ? 'Current records and settings will be replaced. Export a backup first if you need to keep them.'
        : 'Only ${summary!.domainsLabel} will be replaced. Your other records and settings will stay intact.';
    if (!await confirm(context, title, message, action: 'Restore')) {
      return;
    }
    if (!mounted) {
      return;
    }
    setState(() {
      busy = true;
      busyAction = 'restore';
    });
    await guarded(
      context,
      () async {
        await ref.read(databaseProvider).restore(decoded!);
        await NativeSession.channel.invokeMethod('automationReset');
        await AutomationSync.configure(
          await ref.read(databaseProvider).readAll(),
        );
        await NativeSession.stop();
        unawaited(
          cleanAppStorageCache(
            ref.read(databaseProvider),
            clearMemoryCaches: true,
          ),
        );
        final running = (await ref.read(databaseProvider).readAll()).running;
        if (running != null && mounted) {
          if (!await NativeSession.cache(running) || !mounted) return;
          await PermissionHints.perform<bool>(
            context,
            'start',
            () => NativeSession.start(running),
          );
        }
      },
      success: summary!.isFull ? 'Backup restored' : 'Selected data restored',
      successIcon: DataAction.restored.icon,
    );
    if (mounted) {
      setState(() => busy = false);
    }
  }

  Future<void> clear() async {
    final typed = TextEditingController();
    final approved = await panel<bool>(
      context,
      StatefulBuilder(
        builder: (c, setLocal) => PanelContent(
          header: Text(
            'Clear everything?',
            style: Theme.of(c).textTheme.titleLarge,
          ),
          footer: PanelActions(
            children: [
              AppButton(
                label: 'Clear all data',
                quiet: true,
                destructive: true,
                onPressed: typed.text == 'DELETE'
                    ? () => Navigator.pop(c, true)
                    : null,
              ),
              AppButton(
                label: 'Cancel',
                quiet: true,
                onPressed: () => Navigator.pop(c, false),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'All hours, transactions, rules, and settings will be removed. This cannot be undone. Type DELETE to confirm.',
              ),
              const SizedBox(height: 20),
              TextField(
                controller: typed,
                onChanged: (_) => setLocal(() {}),
                decoration: const InputDecoration(labelText: 'Confirmation'),
              ),
            ],
          ),
        ),
      ),
    );
    typed.dispose();
    if (approved == true && mounted) {
      await guarded(
        context,
        () async {
          await ref.read(databaseProvider).clear();
          await NativeSession.channel.invokeMethod('automationReset');
          await NativeSession.stop();
          unawaited(
            cleanAppStorageCache(
              ref.read(databaseProvider),
              clearMemoryCaches: true,
            ),
          );
        },
        success: 'All data cleared',
        successIcon: DataAction.deleted.icon,
      );
    }
  }

  @override
  Widget build(BuildContext c) {
    final d = widget.data;
    final theme = d.prefs['theme'] ?? 'system';
    final uiStyle = UiStyle.parse(d.prefs['uiStyle']);
    final uiDensity = UiDensity.parse(d.prefs['uiDensity']);
    final tokens = Design.styleOf(c);
    final colors = Theme.of(c).colorScheme;
    final dark = Theme.of(c).brightness == Brightness.dark;
    final cardRadius = BorderRadius.circular(tokens.cardRadius);
    final badgeRadius = (tokens.controlRadius - 2).clamp(4.0, 14.0).toDouble();
    final pillRadius = (tokens.controlRadius - 4).clamp(4.0, 12.0).toDouble();
    final divider = Divider(
      height: 1,
      thickness: tokens.borderWidth,
      indent: 50,
      color: colors.outlineVariant.withValues(alpha: dark ? .85 : .95),
    );
    final fullDivider = Divider(
      height: 1,
      thickness: tokens.borderWidth,
      color: colors.outlineVariant.withValues(alpha: dark ? .85 : .95),
    );

    Widget groupLabel(String text) => Padding(
      padding: const EdgeInsets.only(left: 4, top: 2, bottom: 8),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10.5,
          letterSpacing: 1.4,
          fontWeight: FontWeight.w700,
          color: colors.onSurfaceVariant,
        ),
      ),
    );

    Widget fieldEyebrow(String text) => Padding(
      padding: const EdgeInsets.only(left: 2, bottom: 8),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10,
          letterSpacing: 1.2,
          fontWeight: FontWeight.w700,
          color: colors.onSurfaceVariant,
        ),
      ),
    );

    Widget iconBadge(IconData icon, {bool accent = false}) => Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        color: accent ? colors.primaryContainer : colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(badgeRadius),
        border: Border.all(
          width: tokens.borderWidth,
          color: accent
              ? colors.primary.withValues(alpha: dark ? .40 : .28)
              : colors.outlineVariant,
        ),
      ),
      child: Icon(
        icon,
        size: 17,
        color: accent ? colors.primary : colors.onSurfaceVariant,
      ),
    );

    Widget valuePill(String text, {bool accent = false}) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: accent ? colors.primaryContainer : colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(pillRadius),
        border: Border.all(
          width: tokens.borderWidth,
          color: accent
              ? colors.primary.withValues(alpha: dark ? .40 : .28)
              : colors.outlineVariant,
        ),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontFamily: 'Geist Mono',
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          fontFeatures: const [FontFeature.tabularFigures()],
          color: accent ? colors.primary : colors.onSurfaceVariant,
        ),
      ),
    );

    final chevron = Icon(
      LucideIcons.chevronRight,
      size: 17,
      color: colors.onSurfaceVariant,
    );

    return PageBody(
      title: 'SETTINGS',
      subtitle: 'Preferences & storage',
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            groupLabel('WORKSPACE'),
            Surface(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              borderRadius: cardRadius,
              child: Column(
                children: [
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: iconBadge(LucideIcons.activity, accent: true),
                    title: const Text('Activity logs'),
                    subtitle: const Text('Time, location and recorded actions'),
                    trailing: chevron,
                    onTap: withFeedback(() => panel(c, const LogsSheet())),
                  ),
                  divider,
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: iconBadge(LucideIcons.workflow, accent: true),
                    title: const Text('Syntax builder'),
                    subtitle: const Text('Conditions, rules & automation'),
                    trailing: Icon(
                      LucideIcons.arrowUpRight,
                      size: 17,
                      color: colors.primary,
                    ),
                    onTap: withFeedback(() => openSyntaxBuilder(c)),
                  ),
                ],
              ),
            ),
          ],
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            groupLabel('NOTIFICATIONS & OVERLAYS'),
            Surface(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              borderRadius: cardRadius,
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: iconBadge(LucideIcons.bell),
                title: const Text('Notifications & overlays'),
                subtitle: const Text(
                  'Transaction alerts, sounds & floating confirmation',
                ),
                trailing: chevron,
                onTap: withFeedback(() => _openNotificationsSheet(c)),
              ),
            ),
          ],
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            groupLabel('APPEARANCE'),
            Surface(
              padding: const EdgeInsets.all(16),
              borderRadius: cardRadius,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  fieldEyebrow('COLOR MODE'),
                  Listener(
                    onPointerDown: (event) => themeOrigin = event.position,
                    child: _SettingsThemeControl(
                      selected: theme,
                      onChanged: changeTheme,
                    ),
                  ),
                  const SizedBox(height: 12),
                  fullDivider,
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: iconBadge(LucideIcons.palette, accent: true),
                    title: const Text('Interface & density'),
                    subtitle: Text('${uiStyle.label} · ${uiDensity.label}'),
                    trailing: chevron,
                    onTap: withFeedback(() => _openInterfaceSheet(c)),
                  ),
                  fullDivider,
                  const SizedBox(height: 14),
                  fieldEyebrow('CURRENCY'),
                  selectField(
                    'Display currency',
                    d.currency,
                    currencyDigits.keys.toList(),
                    (v) async {
                      await guarded(c, () async {
                        await ref.read(databaseProvider).pref('currency', v);
                        if (c.mounted) {
                          toast(
                            c,
                            'Showing $v records. Existing amounts retain their currency.',
                            icon: DataAction.updated.icon,
                          );
                        }
                      });
                    },
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Finance totals and charts use this currency. Calendar records keep their original currency.',
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.45,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            groupLabel('DATA & FEEDBACK'),
            Surface(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              borderRadius: cardRadius,
              child: Column(
                children: [
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: iconBadge(LucideIcons.tags),
                    title: const Text('Categories'),
                    subtitle: Text('${d.categories.length} categories'),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        valuePill('${d.categories.length}'),
                        const SizedBox(width: 6),
                        chevron,
                      ],
                    ),
                    onTap: withFeedback(
                      () => manage('categories', d.categories),
                    ),
                  ),
                  divider,
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: iconBadge(LucideIcons.creditCard),
                    title: const Text('Payment methods'),
                    subtitle: Text('${d.methods.length} ways to pay'),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        valuePill('${d.methods.length}'),
                        const SizedBox(width: 6),
                        chevron,
                      ],
                    ),
                    onTap: withFeedback(() => manage('methods', d.methods)),
                  ),
                  divider,
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    secondary: iconBadge(LucideIcons.volume2),
                    title: const Text('Sound effects'),
                    subtitle: const Text(
                      'Soft clicks, transitions, and timer cues',
                    ),
                    value: d.prefs['sound'] == 'true',
                    onChanged: (v) async {
                      ActionFeedback.tap();
                      await guarded(
                        c,
                        () async {
                          await ref.read(databaseProvider).pref('sound', v);
                          ActionFeedback.soundEnabled = v;
                        },
                        success: 'Sound effects ${v ? 'enabled' : 'disabled'}',
                        successIcon: v
                            ? DataAction.enabled.icon
                            : DataAction.disabled.icon,
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            groupLabel('BACKUP & STORAGE'),
            Surface(
              padding: const EdgeInsets.all(16),
              borderRadius: cardRadius,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Save a backup somewhere safe. Removing the app removes the data stored on this phone.',
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.45,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: withFeedback(busy ? null : backup),
                    icon: const Icon(LucideIcons.download, size: 18),
                    label: SkeletonValue(
                      loading: busy && busyAction == 'backup',
                      semanticsLabel: 'Exporting backup',
                      child: const Text('Export data'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: withFeedback(busy ? null : restore),
                    icon: const Icon(LucideIcons.upload, size: 18),
                    label: SkeletonValue(
                      loading: busy && busyAction == 'restore',
                      semanticsLabel: 'Restoring backup',
                      child: const Text('Restore a backup'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextButton.icon(
                    onPressed: withFeedback(busy ? null : clearCache),
                    style: TextButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      side: BorderSide.none,
                      foregroundColor: colors.onSurfaceVariant,
                    ),
                    icon: const Icon(LucideIcons.sparkles, size: 18),
                    label: SkeletonValue(
                      loading: busy && busyAction == 'cache',
                      semanticsLabel: 'Clearing cache',
                      child: const Text('Clear cache'),
                    ),
                  ),
                  const SizedBox(height: 12),
                  fullDivider,
                  const SizedBox(height: 6),
                  TextButton.icon(
                    onPressed: withFeedback(busy ? null : clear),
                    icon: Icon(
                      LucideIcons.trash2,
                      size: 16,
                      color: colors.error,
                    ),
                    label: Text(
                      'Clear all data',
                      style: TextStyle(color: colors.error),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            groupLabel('ABOUT & UPDATES'),
            Surface(
              padding: EdgeInsets.zero,
              borderRadius: cardRadius,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            iconBadge(LucideIcons.compass, accent: true),
                            const SizedBox(width: 12),
                            const Expanded(
                              child: Text(
                                'FrekiHub',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -0.3,
                                ),
                              ),
                            ),
                            valuePill(
                              'v${appVersion?.versionName ?? '1.10.1'}',
                              accent: true,
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'A personal place for your time and money.\nVersion ${appVersion?.versionName ?? '1.10.1'} · Local storage · No account',
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.6,
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  fullDivider,
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 4,
                    ),
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: iconBadge(LucideIcons.refreshCw, accent: true),
                      title: SkeletonValue(
                        loading: busy && busyAction == 'update',
                        semanticsLabel: 'Checking for updates',
                        child: const Text('Check for updates'),
                      ),
                      subtitle: Text(
                        appVersion != null
                            ? 'Current version ${appVersion!.label}'
                            : 'Check for a newer APK release',
                      ),
                      trailing: chevron,
                      onTap: withFeedback(busy ? null : _checkUpdates),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _openNotificationsSheet(BuildContext c) => panel<void>(
    c,
    PanelContent(
      header: const PanelHeading(title: 'Notifications & overlays'),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(LucideIcons.bell, size: 18),
            title: const Text('Saved-transaction notifications'),
            subtitle: const Text('Confirm amounts and merchants after saving'),
            trailing: const Icon(LucideIcons.chevronRight, size: 17),
            onTap: withFeedback(
              () => guarded(c, () async {
                final allowed = await PermissionHints.request<bool>(
                  c,
                  'receiptNotificationPermission',
                  manage: true,
                );
                if (allowed == null) return;
                if (allowed == true) {
                  await AutomationSync.reconcile(ref.read(databaseProvider));
                  if (c.mounted) {
                    toast(c, 'Saved-transaction notifications enabled');
                  }
                } else if (c.mounted) {
                  toast(c, 'Allow FrekiHub notifications in Android settings');
                }
              }),
            ),
          ),
          const Divider(height: 1),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(LucideIcons.volume2, size: 18),
            title: const Text('Notification sounds'),
            subtitle: const Text(
              'Choose a tone or Silent for each notification type',
            ),
            trailing: const Icon(LucideIcons.chevronRight, size: 17),
            onTap: withFeedback(notificationSounds),
          ),
          const Divider(height: 1),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(LucideIcons.layers, size: 18),
            title: const Text('Confirm over other apps'),
            subtitle: const Text(
              'Review your session before clocking out from notifications or floating pill',
            ),
            trailing: const Icon(LucideIcons.chevronRight, size: 17),
            onTap: withFeedback(overlayPermission),
          ),
        ],
      ),
    ),
  );

  Future<void> _openInterfaceSheet(BuildContext c) => panel<void>(
    c,
    Consumer(
      builder: (sheetCtx, sheetRef, _) {
        final live = sheetRef.watch(dataProvider).value ?? widget.data;
        final liveStyle = UiStyle.parse(live.prefs['uiStyle']);
        final liveDensity = UiDensity.parse(live.prefs['uiDensity']);
        final colors = Theme.of(sheetCtx).colorScheme;
        Widget eyebrow(String text) => Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 8),
          child: Text(
            text,
            style: TextStyle(
              fontSize: 10,
              letterSpacing: 1.2,
              fontWeight: FontWeight.w700,
              color: colors.onSurfaceVariant,
            ),
          ),
        );
        return PanelContent(
          header: const PanelHeading(title: 'Interface & density'),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              eyebrow('INTERFACE STYLE'),
              Listener(
                onPointerDown: (event) => themeOrigin = event.position,
                child: _SettingsUiStyleControl(
                  selected: liveStyle,
                  onChanged: changeUiStyle,
                ),
              ),
              const SizedBox(height: 16),
              eyebrow('DENSITY'),
              Listener(
                onPointerDown: (event) => themeOrigin = event.position,
                child: _SettingsDensityControl(
                  selected: liveDensity,
                  onChanged: changeUiDensity,
                ),
              ),
            ],
          ),
        );
      },
    ),
  );
}

class _ExportOptionsSheet extends StatefulWidget {
  final AppData data;
  const _ExportOptionsSheet({required this.data});

  @override
  State<_ExportOptionsSheet> createState() => _ExportOptionsSheetState();
}

class _ExportOptionsSheetState extends State<_ExportOptionsSheet> {
  final Set<BackupDomain> _selected = BackupDomain.values.toSet();

  String _subtitleFor(BackupDomain domain) {
    final d = widget.data;
    return switch (domain) {
      BackupDomain.sessions =>
        '${d.sessions.length} ${d.sessions.length == 1 ? 'session' : 'sessions'} · ${d.work.batches.length} overtime ${d.work.batches.length == 1 ? 'batch' : 'batches'}',
      BackupDomain.finance =>
        '${d.entries.length} ${d.entries.length == 1 ? 'entry' : 'entries'} · ${d.rules.length} ${d.rules.length == 1 ? 'rule' : 'rules'} · ${d.walletMethods.length} wallets',
      BackupDomain.logs => 'Activity and location snapshots',
      BackupDomain.settings => 'Theme, preferences, automations & formats',
    };
  }

  void _applyPreset(Set<BackupDomain> preset) => setState(() {
    _selected
      ..clear()
      ..addAll(preset);
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final tokens = Design.styleOf(context);
    final isFull = _selected.length == BackupDomain.values.length;
    final isSessionsOnly =
        _selected.length == 1 && _selected.contains(BackupDomain.sessions);
    final isFinanceOnly =
        _selected.length == 1 && _selected.contains(BackupDomain.finance);
    final hairline = Divider(
      height: 1,
      thickness: tokens.borderWidth,
      color: colors.outlineVariant.withValues(alpha: .70),
    );
    return PanelContent(
      header: const PanelHeading(title: 'Export data'),
      footer: PanelActions(
        children: [
          AppButton(
            label: isFull
                ? 'Export full backup'
                : 'Export (${_selected.length} selected)',
            icon: LucideIcons.download,
            onPressed: _selected.isEmpty
                ? null
                : () => Navigator.pop(context, Set<BackupDomain>.of(_selected)),
          ),
          AppButton(
            label: 'Cancel',
            quiet: true,
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ChoiceChip(
                  label: const Text('Full backup'),
                  selected: isFull,
                  onSelected: (_) => _applyPreset(BackupDomain.values.toSet()),
                ),
                const SizedBox(width: 6),
                ChoiceChip(
                  label: const Text('Sessions'),
                  selected: isSessionsOnly,
                  onSelected: (_) => _applyPreset({BackupDomain.sessions}),
                ),
                const SizedBox(width: 6),
                ChoiceChip(
                  label: const Text('Finance'),
                  selected: isFinanceOnly,
                  onSelected: (_) => _applyPreset({BackupDomain.finance}),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < BackupDomain.values.length; i++) ...[
            if (i > 0) hairline,
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _selected.contains(BackupDomain.values[i]),
              onChanged: (checked) => setState(() {
                final domain = BackupDomain.values[i];
                if (checked == true) {
                  _selected.add(domain);
                } else {
                  _selected.remove(domain);
                }
              }),
              title: Text(BackupDomain.values[i].label),
              subtitle: Text(_subtitleFor(BackupDomain.values[i])),
            ),
          ],
        ],
      ),
    );
  }
}

class _SettingsThemeControl extends StatelessWidget {
  final String selected;
  final ValueChanged<String> onChanged;
  const _SettingsThemeControl({
    required this.selected,
    required this.onChanged,
  });

  static const _modes = [
    (id: 'light', label: 'Light', icon: LucideIcons.sun),
    (id: 'dark', label: 'Dark', icon: LucideIcons.moon),
    (id: 'system', label: 'System', icon: LucideIcons.monitor),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final tokens = Design.styleOf(context);
    final outerRadius = tokens.controlRadius;
    final innerRadius = (outerRadius - 3).clamp(3.0, 14.0).toDouble();
    final index = math.max(0, _modes.indexWhere((m) => m.id == selected));
    final alignment = Alignment(-1 + (2 * index) / (_modes.length - 1), 0);
    final dur = Motion.duration(context, 210);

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
      child: SizedBox(
        height: 36,
        child: Stack(
          children: [
            AnimatedAlign(
              alignment: alignment,
              duration: dur,
              curve: Motion.curve,
              child: FractionallySizedBox(
                widthFactor: 1 / _modes.length,
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(innerRadius),
                    color: colors.primary,
                  ),
                ),
              ),
            ),
            Row(
              children: List.generate(_modes.length, (i) {
                final item = _modes[i];
                final active = i == index;
                return Expanded(
                  child: Semantics(
                    button: true,
                    selected: active,
                    label: item.label,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(innerRadius),
                      onTap: () => onChanged(item.id),
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  item.icon,
                                  size: 13.5,
                                  color: active
                                      ? colors.onPrimary
                                      : colors.onSurfaceVariant,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  item.label,
                                  maxLines: 1,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: active
                                        ? FontWeight.w700
                                        : FontWeight.w600,
                                    color: active
                                        ? colors.onPrimary
                                        : colors.onSurfaceVariant,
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
              }),
            ),
          ],
        ),
      ),
    );
  }
}

class _SettingsDensityControl extends StatelessWidget {
  final UiDensity selected;
  final ValueChanged<UiDensity> onChanged;
  const _SettingsDensityControl({
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final tokens = Design.styleOf(context);
    final outerRadius = tokens.controlRadius;
    final innerRadius = (outerRadius - 3).clamp(3.0, 14.0).toDouble();
    final items = UiDensity.values;
    final index = math.max(0, items.indexOf(selected));
    final alignment = Alignment(index == 0 ? -1 : 1, 0);
    final dur = Motion.duration(context, 210);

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
      child: SizedBox(
        height: 36,
        child: Stack(
          children: [
            AnimatedAlign(
              alignment: alignment,
              duration: dur,
              curve: Motion.curve,
              child: FractionallySizedBox(
                widthFactor: 0.5,
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(innerRadius),
                    color: colors.primary,
                  ),
                ),
              ),
            ),
            Row(
              children: [
                for (final item in items)
                  Expanded(
                    child: Semantics(
                      button: true,
                      selected: item == selected,
                      label: '${item.label} density',
                      child: InkWell(
                        borderRadius: BorderRadius.circular(innerRadius),
                        onTap: () {
                          if (item != selected) onChanged(item);
                        },
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    item == UiDensity.compact
                                        ? LucideIcons.minimize2
                                        : LucideIcons.maximize2,
                                    size: 13,
                                    color: item == selected
                                        ? colors.onPrimary
                                        : colors.onSurfaceVariant,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    item.label,
                                    maxLines: 1,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: item == selected
                                          ? FontWeight.w700
                                          : FontWeight.w600,
                                      color: item == selected
                                          ? colors.onPrimary
                                          : colors.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SettingsUiStyleControl extends StatelessWidget {
  final UiStyle selected;
  final ValueChanged<UiStyle> onChanged;
  const _SettingsUiStyleControl({
    required this.selected,
    required this.onChanged,
  });

  static final Map<(UiStyle, bool), ThemeData> _previewThemes = {};

  static ThemeData _themeFor(UiStyle style, bool dark) => _previewThemes
      .putIfAbsent((style, dark), () => Design.theme(dark, style: style));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final tokens = Design.styleOf(context);
    final cardOuterRadius = tokens.controlRadius.clamp(8.0, 18.0).toDouble();
    final dur = Motion.duration(context, 180);

    Widget buildPair(int start) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: _buildCard(
            context,
            item: UiStyle.values[start],
            active: selected == UiStyle.values[start],
            dark: dark,
            colors: colors,
            tokens: tokens,
            outerRadius: cardOuterRadius,
            duration: dur,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _buildCard(
            context,
            item: UiStyle.values[start + 1],
            active: selected == UiStyle.values[start + 1],
            dark: dark,
            colors: colors,
            tokens: tokens,
            outerRadius: cardOuterRadius,
            duration: dur,
          ),
        ),
      ],
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [buildPair(0), const SizedBox(height: 8), buildPair(2)],
    );
  }

  Widget _buildCard(
    BuildContext context, {
    required UiStyle item,
    required bool active,
    required bool dark,
    required ColorScheme colors,
    required AppStyleTokens tokens,
    required double outerRadius,
    required Duration duration,
  }) {
    final itemTokens = AppStyleTokens.forStyle(item, dark: dark);
    final previewTheme = _themeFor(item, dark);
    final previewColors = previewTheme.colorScheme;
    final previewCanvas = previewTheme.scaffoldBackgroundColor;
    final previewRadius = (itemTokens.controlRadius * 0.72)
        .clamp(5.0, 12.0)
        .toDouble();
    final miniCardRadius = (itemTokens.cardRadius * 0.42)
        .clamp(4.0, 10.0)
        .toDouble();
    final miniPillRadius = (itemTokens.buttonRadius * 0.5)
        .clamp(2.5, 999.0)
        .toDouble();

    return Semantics(
      button: true,
      selected: active,
      label: '${item.label} style, ${item.tagline}',
      child: AnimatedContainer(
        duration: duration,
        curve: Motion.curve,
        decoration: BoxDecoration(
          color: active
              ? colors.primaryContainer.withValues(alpha: dark ? .52 : .68)
              : colors.surfaceContainerLow,
          borderRadius: BorderRadius.circular(outerRadius),
          border: Border.all(
            color: active ? colors.primary : colors.outlineVariant,
            width: active
                ? math.max(1.6, tokens.borderWidth + 0.6)
                : tokens.borderWidth,
          ),
        ),
        child: Material(
          type: MaterialType.transparency,
          borderRadius: BorderRadius.circular(outerRadius),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () {
              if (!active) onChanged(item);
            },
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    height: 50,
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: item == UiStyle.liquidGlass
                                  ? null
                                  : previewCanvas,
                              gradient: item == UiStyle.liquidGlass
                                  ? LinearGradient(
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                      colors: dark
                                          ? const [
                                              Color(0xff0b2545),
                                              Color(0xff101a2c),
                                              Color(0xff1e2952),
                                            ]
                                          : const [
                                              Color(0xffbae6fd),
                                              Color(0xffeaf0f8),
                                              Color(0xffc7d2fe),
                                            ],
                                    )
                                  : null,
                              borderRadius: BorderRadius.circular(
                                previewRadius,
                              ),
                              border: Border.all(
                                color: item == UiStyle.liquidGlass
                                    ? Colors.white.withValues(
                                        alpha: dark ? .22 : .85,
                                      )
                                    : previewColors.outlineVariant,
                                width: itemTokens.borderWidth,
                              ),
                            ),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: item == UiStyle.liquidGlass
                                    ? previewColors.surface.withValues(
                                        alpha: dark ? .52 : .68,
                                      )
                                    : previewColors.surface,
                                borderRadius: BorderRadius.circular(
                                  miniCardRadius,
                                ),
                                border: Border.all(
                                  color: item == UiStyle.liquidGlass
                                      ? Colors.white.withValues(
                                          alpha: dark ? .28 : .90,
                                        )
                                      : item == UiStyle.cupertino && dark
                                      ? Colors.white.withValues(alpha: 0.12)
                                      : previewColors.outlineVariant,
                                  width: itemTokens.borderWidth,
                                ),
                                boxShadow: itemTokens.flatSurfaces
                                    ? null
                                    : itemTokens.cardShadows,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Container(
                                          height: 4,
                                          decoration: BoxDecoration(
                                            color: previewColors.onSurface
                                                .withValues(alpha: .70),
                                            borderRadius: BorderRadius.circular(
                                              2,
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      Container(
                                        width: 6,
                                        height: 6,
                                        decoration: BoxDecoration(
                                          color: previewColors.primary,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                    ],
                                  ),
                                  Row(
                                    children: [
                                      Expanded(
                                        flex: 3,
                                        child: Container(
                                          height: 8,
                                          decoration: BoxDecoration(
                                            color: previewColors.primary,
                                            borderRadius: BorderRadius.circular(
                                              miniPillRadius,
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      Expanded(
                                        flex: 2,
                                        child: Container(
                                          height: 8,
                                          decoration: BoxDecoration(
                                            color: previewColors
                                                .surfaceContainerLow,
                                            borderRadius: BorderRadius.circular(
                                              miniPillRadius,
                                            ),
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
                        if (active)
                          Positioned(
                            top: 3,
                            right: 3,
                            child: Container(
                              width: 15,
                              height: 15,
                              decoration: BoxDecoration(
                                color: colors.primary,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                LucideIcons.check,
                                size: 9.5,
                                color: colors.onPrimary,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      item.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                        letterSpacing: item == UiStyle.atelier ? 0.3 : -0.1,
                        color: active
                            ? colors.primary
                            : colors.onSurfaceVariant,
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

class _ManageList extends ConsumerStatefulWidget {
  final String setting;
  final List<String> initial;
  const _ManageList({required this.setting, required this.initial});
  @override
  ConsumerState<_ManageList> createState() => _ManageListState();
}

class _ManageListState extends ConsumerState<_ManageList> {
  late List<String> items;
  final name = TextEditingController();
  bool saving = false;
  String? savingItem;
  @override
  void initState() {
    super.initState();
    items = [...widget.initial];
  }

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  Future<void> save(List<String> next, {bool clearName = false}) async {
    if (saving) return;
    final previous = [...items];
    final removed = previous.where((item) => !next.contains(item)).toList();
    setState(() {
      saving = true;
      savingItem = clearName
          ? null
          : previous.firstWhere(
              (item) => !next.contains(item),
              orElse: () => '',
            );
      items = next;
      if (clearName) name.clear();
    });
    var committed = false;
    await guarded(context, () async {
      final db = ref.read(databaseProvider);
      await db.transaction(() async {
        await db.pref(widget.setting, jsonEncode(next));
        if (widget.setting == 'methods') {
          final prefs = await db.readPreferences();
          final data = AppData(const [], const [], const [], prefs);
          final hidden = {...data.hiddenWallets};
          for (final item in removed) {
            hidden.add(item.trim().toLowerCase());
          }
          for (final item in next) {
            hidden.remove(item.trim().toLowerCase());
          }
          await db.pref('hiddenWallets', jsonEncode(hidden.toList()));
          final order = List<String>.from(
            jsonDecode(prefs['walletOrder'] ?? '[]') as List,
          );
          var orderChanged = false;
          for (final item in next) {
            if (!order.contains(item)) {
              order.add(item);
              orderChanged = true;
            }
          }
          if (removed.isNotEmpty) {
            order.removeWhere((w) => removed.contains(w));
            orderChanged = true;
            final config = AutomationSync.config(data);
            final apps = Set<String>.from(config['apps'] as List? ?? []);
            var appsChanged = false;
            for (final item in removed) {
              final pkg = prefs['wallet:$item:package'];
              if (pkg != null && apps.remove(pkg)) {
                appsChanged = true;
              }
              final img = prefs['wallet:$item:image'];
              if (img != null) {
                await (db.delete(
                  db.preferences,
                )..where((t) => t.key.equals('wallet:$item:image'))).go();
                unawaited(discardWalletCardImage(img));
              }
            }
            if (appsChanged) {
              config['apps'] = apps.toList();
              await db.pref('automation', jsonEncode(config));
            }
          }
          if (orderChanged) {
            await db.pref('walletOrder', jsonEncode(order));
          }
        }
      });
      committed = true;
      if (widget.setting == 'methods') {
        unawaited(cleanAppStorageCache(db));
        unawaited(
          db.readAll().then(AutomationSync.configure).catchError((Object _) {}),
        );
      }
      if (!mounted) return;
      dataToast(
        context,
        widget.setting == 'categories' ? 'Category' : 'Payment method',
        clearName ? DataAction.saved : DataAction.deleted,
      );
    });
    if (mounted) {
      setState(() {
        saving = false;
        savingItem = null;
        if (!committed) items = previous;
      });
    }
  }

  Future<void> _pickInstalledApp() async {
    if (saving) return;
    setState(() => saving = true);
    List<Map<String, dynamic>> installed;
    try {
      installed =
          (await NativeSession.channel.invokeListMethod('notificationApps') ??
                  [])
              .map((a) => Map<String, dynamic>.from(a as Map))
              .toList();
    } catch (_) {
      if (mounted) {
        setState(() => saving = false);
        toast(context, 'Could not load installed apps.', error: true);
      }
      return;
    }
    if (!mounted) return;
    setState(() => saving = false);
    var query = '';
    final picked = await panel<Map<String, dynamic>>(
      context,
      StatefulBuilder(
        builder: (c, setLocal) {
          final filtered = query.trim().isEmpty
              ? installed
              : installed.where((app) {
                  final n = (app['name'] as String? ?? '').toLowerCase();
                  final p = (app['package'] as String? ?? '').toLowerCase();
                  final q = query.trim().toLowerCase();
                  return n.contains(q) || p.contains(q);
                }).toList();
          return PanelContent(
            header: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const PanelHeading(title: 'Pick payment app'),
                const SizedBox(height: 12),
                TextField(
                  onChanged: (v) => setLocal(() => query = v),
                  decoration: const InputDecoration(
                    labelText: 'Search installed apps',
                    prefixIcon: Icon(LucideIcons.search, size: 18),
                  ),
                ),
              ],
            ),
            footer: AppButton(
              label: 'Cancel',
              secondary: true,
              onPressed: () => Navigator.pop(c),
            ),
            scrollable: true,
            child: filtered.isEmpty
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text('No matching apps found.'),
                    ),
                  )
                : ListView.builder(
                    itemCount: filtered.length,
                    itemBuilder: (c, i) {
                      final app = filtered[i];
                      final pkg = (app['package'] as String? ?? '').trim();
                      final rawName = (app['name'] as String? ?? '').trim();
                      final appName = rawName.isEmpty ? pkg : rawName;
                      final added = items.any(
                        (s) => s.toLowerCase() == appName.toLowerCase(),
                      );
                      return ListTile(
                        title: Text(appName),
                        subtitle: Text(
                          pkg,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: added
                            ? const Icon(LucideIcons.check, size: 18)
                            : null,
                        onTap: () =>
                            Navigator.pop(c, {'name': appName, 'package': pkg}),
                      );
                    },
                  ),
          );
        },
      ),
    );
    if (picked == null || !mounted) return;
    final pkg = (picked['package'] as String? ?? '').trim();
    final rawName = (picked['name'] as String? ?? '').trim();
    final appName = rawName.isEmpty ? pkg : rawName;
    if (appName.isEmpty || pkg.isEmpty) return;

    setState(() => saving = true);
    try {
      final db = ref.read(databaseProvider);
      final nextMethods =
          items.any((s) => s.toLowerCase() == appName.toLowerCase())
          ? items
          : [...items, appName];
      await db.transaction(() async {
        final data = await db.readAll();
        final hidden = {...data.hiddenWallets}..remove(appName.toLowerCase());
        await db.pref('methods', jsonEncode(nextMethods));
        await db.pref('hiddenWallets', jsonEncode(hidden.toList()));
        final order = [...walletStoredOrder(data.prefs)];
        if (!order.contains(appName)) {
          order.add(appName);
          await db.pref('walletOrder', jsonEncode(order));
        }
        await db.pref('wallet:$appName:package', pkg);
        await db.pref('wallet:$appName:style', WalletSkin.byName(appName).id);
        final config = AutomationSync.config(data);
        final apps = Set<String>.from(config['apps'] as List? ?? []);
        apps.add(pkg);
        config['apps'] = apps.toList();
        await db.pref('automation', jsonEncode(config));
        await db.pref('purchaseScanning', true);
      });
      try {
        await AutomationSync.configure(await db.readAll());
        if (mounted) {
          await PermissionHints.request<bool>(
            context,
            'notificationPermission',
          );
        }
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        items = nextMethods;
        saving = false;
      });
      dataToast(context, 'Payment method', DataAction.saved);
    } catch (_) {
      if (mounted) {
        setState(() => saving = false);
        toast(context, 'Could not save payment method.', error: true);
      }
    }
  }

  Future<void> _submitNewItem(BuildContext c) async {
    if (saving) return;
    final value = name.text.trim();
    if (value.isEmpty ||
        items.any((s) => s.toLowerCase() == value.toLowerCase())) {
      toast(c, 'Enter a new, unique name.', error: true);
      return;
    }
    await save([...items, value], clearName: true);
  }

  @override
  Widget build(BuildContext c) => PanelContent(
    header: Column(
      children: [
        PanelHeading(
          title: widget.setting == 'categories'
              ? 'Categories'
              : 'Payment methods',
          trailing: IconButton(
            tooltip: 'Close',
            onPressed: withFeedback(() => Navigator.pop(c)),
            icon: const Icon(LucideIcons.x, size: 18),
          ),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: name,
          textCapitalization: TextCapitalization.words,
          onSubmitted: (_) => _submitNewItem(c),
          decoration: InputDecoration(
            labelText: 'Add a name',
            suffixIcon: IconButton(
              tooltip: 'Add',
              onPressed: withFeedback(saving ? null : () => _submitNewItem(c)),
              icon: SkeletonValue(
                loading: saving && savingItem == null,
                semanticsLabel: 'Saving list item',
                child: const Icon(LucideIcons.plus),
              ),
            ),
          ),
        ),
        if (widget.setting == 'methods') ...[
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: withFeedback(saving ? null : _pickInstalledApp),
              icon: const Icon(LucideIcons.smartphone, size: 18),
              label: const Text('Pick installed app'),
            ),
          ),
        ],
      ],
    ),
    footer: AppButton(label: 'Done', onPressed: () => Navigator.pop(c)),
    scrollable: true,
    child: ListView(
      children: items
          .map(
            (item) => ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 24),
              title: Text(item),
              trailing: IconButton(
                tooltip: 'Remove $item',
                onPressed: withFeedback(
                  saving || items.length <= 1
                      ? null
                      : () async {
                          await save(items.where((s) => s != item).toList());
                        },
                ),
                icon: SkeletonValue(
                  loading: saving && savingItem == item,
                  semanticsLabel: 'Removing $item',
                  child: Icon(
                    LucideIcons.x,
                    size: 18,
                    color: saving || items.length <= 1
                        ? null
                        : Theme.of(c).colorScheme.error,
                  ),
                ),
              ),
            ),
          )
          .toList(),
    ),
  );
}
