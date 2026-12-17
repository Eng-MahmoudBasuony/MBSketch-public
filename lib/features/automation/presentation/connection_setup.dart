import 'package:flutter/material.dart';

import '../../../l10n/app_strings.dart';
import '../../design_system/presentation/buttons/app_button.dart';
import '../../design_system/presentation/typography/app_text.dart';
import '../domain/editor_grant.dart';
import '../domain/editor_edits.dart';
import 'connection_art.dart';

extension AccessTitle on EditAccess {
  String title(BuildContext context) => switch (this) {
    EditAccess.readOnly => context.l10n.mcpReadOnly,
    EditAccess.ask => context.l10n.mcpAsk,
    EditAccess.full => context.l10n.mcpFull,
  };
}

ButtonStyle connectionButtonStyle(BuildContext context) {
  final theme = Theme.of(context);
  final colors = theme.colorScheme;
  return FilledButton.styleFrom(
    backgroundColor: colors.mint,
    foregroundColor: colors.onMint,
    minimumSize: const Size(0, 48),
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    textStyle: theme.textTheme.labelLarge?.copyWith(
      fontSize: 15,
      fontWeight: FontWeight.w700,
    ),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
  );
}

class ConnectionSetup extends StatelessWidget {
  const ConnectionSetup({
    super.key,
    required this.verified,
    required this.client,
    required this.access,
    required this.visual,
    required this.stop,
  });
  final ValueNotifier<bool> verified;
  final bool visual;
  final DesktopClient client;
  final EditAccess access;
  final VoidCallback stop;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final strings = context.l10n;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Icon(client.icon, color: client.tint),
            const SizedBox(width: 10),
            Flexible(
              child: AppText(
                client.label(context),
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Icon(
              access == EditAccess.readOnly
                  ? Icons.lock_outline_rounded
                  : Icons.edit_outlined,
              size: 16,
              color: colors.mint,
            ),
            AppText(
              access.title(context),
              style: TextStyle(color: colors.mint, fontWeight: FontWeight.w600),
            ),
            AppText(visual ? strings.mcpVisualStart : strings.mcpSummary),
          ],
        ),
        const SizedBox(height: 20),
        ValueListenableBuilder<bool>(
          valueListenable: verified,
          builder: (_, read, _) => Row(
            children: [
              Icon(
                read ? Icons.check_circle_outline : Icons.schedule_rounded,
                color: read ? colors.mint : colors.onSurfaceVariant,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AppText(
                  read ? strings.mcpVerified : strings.mcpDesktop,
                  style: TextStyle(height: 1.5, color: colors.onSurface),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        AppButton.primaryIcon(
          onPressed: stop,
          style: connectionButtonStyle(context),
          icon: const Icon(Icons.link_off_rounded),
          label: AppText(strings.mcpStop),
        ),
      ],
    );
  }
}
