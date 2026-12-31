part of 'screens.dart';

class _SelectionField extends StatefulWidget {
  final String label, value;
  final List<String> values;
  final ValueChanged<String> changed;
  const _SelectionField({
    required this.label,
    required this.value,
    required this.values,
    required this.changed,
  });
  @override
  State<_SelectionField> createState() => _SelectionFieldState();
}

class _SelectionFieldState extends State<_SelectionField> {
  bool open = false;
  Future<void> choose() async {
    if (open || widget.values.isEmpty) return;
    ActionFeedback.tap();
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => open = true);
    final result = await panel<String>(
      context,
      _ChoiceSheet(
        title: widget.label,
        selected: widget.value,
        values: widget.values,
      ),
    );
    if (!mounted) return;
    setState(() => open = false);
    if (result != null &&
        widget.values.contains(result) &&
        result != widget.value) {
      widget.changed(result);
    }
  }

  @override
  Widget build(BuildContext c) {
    final colors = Theme.of(c).colorScheme;
    final tokens = Design.styleOf(c);
    final value = widget.values.contains(widget.value)
        ? widget.value
        : widget.values.firstOrNull ?? 'No options';
    return Semantics(
      button: true,
      label: widget.label,
      value: value,
      enabled: widget.values.isNotEmpty,
      onTap: widget.values.isEmpty ? null : choose,
      child: ExcludeSemantics(
        child: TextButton(
          onPressed: widget.values.isEmpty ? null : choose,
          style: ButtonStyle(
            minimumSize: WidgetStatePropertyAll(
              Size(48, tokens.isCompact ? 46 : 52),
            ),
            padding: WidgetStatePropertyAll(
              EdgeInsets.symmetric(
                horizontal: tokens.isCompact ? 11 : 14,
                vertical: tokens.isCompact ? 7 : 9,
              ),
            ),
            backgroundColor: WidgetStatePropertyAll(colors.surfaceContainerLow),
            foregroundColor: WidgetStatePropertyAll(colors.onSurface),
            alignment: Alignment.centerLeft,
            shape: WidgetStatePropertyAll(
              RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(tokens.controlRadius),
              ),
            ),
            side: WidgetStateProperty.resolveWith(
              (states) => BorderSide(
                color: open || states.contains(WidgetState.focused)
                    ? colors.primary
                    : colors.outlineVariant,
                width: open || states.contains(WidgetState.focused)
                    ? 1.5
                    : tokens.borderWidth,
              ),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.label,
                      style: TextStyle(
                        fontSize: 10.5,
                        letterSpacing: 0.4,
                        color: colors.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              AnimatedRotation(
                turns: open ? .5 : 0,
                duration: Motion.duration(c, 180),
                child: Icon(
                  LucideIcons.chevronDown,
                  size: 16,
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChoiceSheet extends StatefulWidget {
  final String title;
  final String? selected;
  final List<String> values;
  const _ChoiceSheet({
    required this.title,
    required this.values,
    this.selected,
  });
  @override
  State<_ChoiceSheet> createState() => _ChoiceSheetState();
}

class _ChoiceSheetState extends State<_ChoiceSheet> {
  String query = '';
  @override
  Widget build(BuildContext c) {
    final colors = Theme.of(c).colorScheme;
    final tokens = Design.styleOf(c);
    final values = widget.values
        .where((v) => v.toLowerCase().contains(query.toLowerCase()))
        .toList();
    return PanelContent(
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          PanelHeading(
            title: widget.title,
            trailing: IconButton(
              tooltip: 'Close selection',
              onPressed: withFeedback(() => Navigator.pop(c)),
              icon: const Icon(LucideIcons.x, size: 18),
            ),
          ),
          if (widget.values.length > 8)
            Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 12),
              child: TextField(
                onChanged: (v) => setState(() => query = v.trim()),
                decoration: const InputDecoration(
                  hintText: 'Find an option',
                  prefixIcon: Icon(LucideIcons.search, size: 18),
                ),
              ),
            ),
        ],
      ),
      scrollable: true,
      child: values.isEmpty
          ? ListView(
              children: const [
                Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'No matching options',
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            )
          : ListView.separated(
              itemCount: values.length,
              separatorBuilder: (_, _) => const SizedBox(height: 4),
              itemBuilder: (c, i) {
                final selected = values[i] == widget.selected;
                return Semantics(
                  selected: selected,
                  child: Material(
                    color: selected
                        ? colors.primaryContainer
                        : colors.surfaceContainerLow,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(tokens.controlRadius),
                      side: BorderSide(
                        color: selected
                            ? colors.primary
                            : colors.outlineVariant,
                        width: tokens.borderWidth,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                      ),
                      title: Text(
                        values[i],
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: selected
                              ? FontWeight.w600
                              : FontWeight.w500,
                          color: selected
                              ? colors.onPrimaryContainer
                              : colors.onSurface,
                        ),
                      ),
                      trailing: selected
                          ? Icon(
                              LucideIcons.check,
                              size: 18,
                              color: colors.onPrimaryContainer,
                            )
                          : null,
                      onTap: withFeedback(() => Navigator.pop(c, values[i])),
                    ),
                  ),
                );
              },
            ),
    );
  }
}
