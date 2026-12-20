part of '../connection_dialog.dart';

class _ConnectionControls extends StatelessWidget {
  const _ConnectionControls({
    required this.connection,
    required this.phase,
    required this.client,
    required this.access,
    required this.visual,
    required this.onStart,
    required this.onAccess,
    required this.onVisual,
    required this.sync,
    required this.onClient,
  });
  final ConnectionCubit connection;
  final ConnectionPhase phase;
  final DesktopClient client;
  final EditAccess access;
  final bool visual;
  final VoidCallback onStart;
  final ValueChanged<EditAccess> onAccess;
  final ValueChanged<bool> onVisual;
  final (bool, ValueChanged<bool>) sync;
  final ValueChanged<DesktopClient> onClient;
  @override
  Widget build(BuildContext context) {
    final server = connection.endpoint;
    final colors = Theme.of(context).colorScheme;
    final strings = context.l10n;
    final starting = phase == ConnectionPhase.starting;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: AppText(
                server == null ? strings.mcpConnect : strings.mcpRunning,
                style: TextStyle(
                  fontFamily: rtl ? 'Tajawal' : 'Outfit',
                  fontSize: 27,
                  fontWeight: FontWeight.w700,
                  height: 1.2,
                  color: colors.onSurface,
                ),
              ),
            ),
            AppIconButton(
              icon: const Icon(Icons.close_rounded),
              tooltip: strings.close,
              onPressed: () => Navigator.pop(context),
            ),
          ],
        ),
        const SizedBox(height: 6),
        if (server == null) ...[
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final client in DesktopClient.values)
                ChoiceChip(
                  selected: this.client == client,
                  showCheckmark: false,
                  selectedColor: colors.mint.withValues(alpha: .14),
                  side: BorderSide(
                    color: this.client == client ? colors.mint : colors.line,
                  ),
                  avatar: Icon(client.icon, color: client.tint, size: 18),
                  label: AppText(client.label(context)),
                  onSelected: starting ? null : (_) => onClient(client),
                ),
            ],
          ),
          const SizedBox(height: 12),
          _ConnectionPermissions(
            access: access,
            visual: visual,
            starting: starting,
            onAccess: onAccess,
            onVisual: onVisual,
            sync: sync,
          ),
          if (phase == ConnectionPhase.failed)
            AppText(strings.mcpFailed, style: TextStyle(color: colors.error)),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.shield_outlined,
                color: colors.onSurfaceVariant,
                size: 17,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: AppText(
                  strings.mcpDisclosure,
                  style: TextStyle(
                    color: colors.onSurfaceVariant,
                    height: 1.45,
                    fontSize: 12.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          AppButton.primaryIcon(
            onPressed: starting ? connection.stop : onStart,
            style: connectionButtonStyle(context),
            icon: Icon(
              starting ? Icons.close : Icons.power_settings_new_rounded,
              size: 20,
            ),
            label: AppText(starting ? strings.cancel : strings.mcpStart),
          ),
        ] else
          ConnectionSetup(
            client: connection.client,
            access: connection.access,
            verified: connection.verified,
            visual: connection.visual,
            stop: connection.stop,
          ),
      ],
    );
  }
}
