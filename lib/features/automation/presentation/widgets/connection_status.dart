part of '../connection_art.dart';

class _ConnectionStatus extends StatelessWidget {
  const _ConnectionStatus({required this.phase});
  final ConnectionPhase phase;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final text = context.l10n;
    final running = phase == ConnectionPhase.running;
    final status = switch (phase) {
      ConnectionPhase.running => text.mcpOnline,
      ConnectionPhase.starting => text.mcpStarting,
      _ => text.mcpOff,
    };
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      runSpacing: 6,
      children: [
        AppText(
          text.mcpServer,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            color: running ? colors.mint.withValues(alpha: .12) : colors.panel,
            border: Border.all(
              color: running ? colors.mint.withValues(alpha: .32) : colors.line,
            ),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.circle,
                  size: 7,
                  color: running ? colors.mint : colors.onSurfaceVariant,
                ),
                const SizedBox(width: 7),
                Flexible(
                  child: AppText(
                    status,
                    style: TextStyle(
                      color: running ? colors.mint : colors.onSurface,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
