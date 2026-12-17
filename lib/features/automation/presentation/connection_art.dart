import 'package:flutter/material.dart';

import '../../../l10n/app_strings.dart';
import '../../design_system/presentation/branding/brand_logo.dart';
import '../../design_system/presentation/typography/app_text.dart';
import '../domain/editor_grant.dart';
import 'connection_cubit.dart';

part 'widgets/connection_painters.dart';
part 'widgets/connection_status.dart';
part 'widgets/link_illustration.dart';

extension ClientAppearance on DesktopClient {
  String label(BuildContext context) => switch (this) {
    DesktopClient.codex => context.l10n.mcpClient,
    DesktopClient.claude => context.l10n.mcpClaude,
    DesktopClient.cursor => context.l10n.mcpCursor,
  };
  IconData get icon => switch (this) {
    DesktopClient.codex => Icons.terminal_rounded,
    DesktopClient.claude => Icons.wb_sunny_rounded,
    DesktopClient.cursor => Icons.near_me_rounded,
  };
  Color get tint => switch (this) {
    DesktopClient.codex => BrandPalette.sky,
    DesktopClient.claude => const Color(0xffee885f),
    DesktopClient.cursor => const Color(0xff9396ac),
  };
}

/// Connection-specific accent with a darker counterpart on light surfaces.
extension ConnectionColors on ColorScheme {
  Color get mint => brightness == Brightness.dark
      ? const Color(0xff57e3b6)
      : const Color(0xff00694e);
  Color get onMint =>
      brightness == Brightness.dark ? const Color(0xff102923) : Colors.white;
  Color get panel => Color.lerp(
    surface,
    brightness == Brightness.dark
        ? const Color(0xff282421)
        : const Color(0xfffaf9f6),
    .78,
  )!;
  Color get line => onSurface.withValues(alpha: .14);
}

class ConnectionArt extends StatelessWidget {
  const ConnectionArt({
    super.key,
    required this.phase,
    required this.client,
    required this.project,
    required this.compact,
  });
  final ConnectionPhase phase;
  final DesktopClient client;
  final String project;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final text = context.l10n;
    final running = phase == ConnectionPhase.running;
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: CustomPaint(
        painter: _NetworkBackdrop(colors, running),
        child: Padding(
          padding: EdgeInsets.all(compact ? 14 : 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              _ConnectionStatus(phase: phase),
              if (!compact)
                Expanded(
                  child: Center(
                    child: FittedBox(
                      child: _LinkIllustration(
                        running: running,
                        client: client,
                      ),
                    ),
                  ),
                )
              else
                const SizedBox(height: 10),
              if (!compact) ...[
                AppText(
                  text.mcpProject,
                  style: TextStyle(
                    fontSize: 12,
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 6),
              ],
              Row(
                children: [
                  Icon(
                    Icons.movie_creation_outlined,
                    size: 18,
                    color: colors.onSurfaceVariant,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Tooltip(
                      message: project,
                      child: AppText(
                        project,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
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
    );
  }
}
