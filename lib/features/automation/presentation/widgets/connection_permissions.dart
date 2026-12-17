part of '../connection_dialog.dart';

class _ConnectionPermissions extends StatelessWidget {
  const _ConnectionPermissions({
    required this.access,
    required this.visual,
    required this.starting,
    required this.onAccess,
    required this.onVisual,
  });
  final EditAccess access;
  final bool visual, starting;
  final ValueChanged<EditAccess> onAccess;
  final ValueChanged<bool> onVisual;
  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    final colors = Theme.of(context).colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppText(
          strings.mcpChoose,
          style: TextStyle(
            color: colors.onSurfaceVariant,
            height: 1.4,
            fontSize: 14,
          ),
        ),
        const SizedBox(height: 8),
        for (final mode in EditAccess.values) ...[
          _AccessChoice(
            icon: switch (mode) {
              EditAccess.readOnly => Icons.visibility_outlined,
              EditAccess.ask => Icons.fact_check_outlined,
              EditAccess.full => Icons.bolt_rounded,
            },
            title: mode.title(context),
            detail: switch (mode) {
              EditAccess.readOnly =>
                visual ? strings.mcpReadHint : strings.mcpSummaryDetails,
              EditAccess.ask => strings.mcpAskHint,
              EditAccess.full => strings.mcpFullHint,
            },
            selected: access == mode,
            onSelect: starting ? null : () => onAccess(mode),
          ),
          const SizedBox(height: 6),
        ],
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: AppText(strings.mcpAdvanced),
          children: [
            SwitchListTile(
              title: AppText(strings.mcpVisualStart),
              subtitle: AppText(strings.mcpVisualDisclosure),
              value: visual,
              onChanged: starting || access != EditAccess.readOnly
                  ? null
                  : onVisual,
            ),
            ListTile(
              title: AppText(strings.mcpSummary),
              subtitle: AppText(strings.mcpSummaryDetails),
            ),
          ],
        ),
        if (access != EditAccess.readOnly)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: AppText(
              strings.mcpWriteWarning,
              style: TextStyle(color: colors.error, fontSize: 13),
            ),
          ),
      ],
    );
  }
}
