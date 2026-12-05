import 'package:flutter/material.dart';

import '../app_feedback_cubit.dart';
import '../../buttons/app_button.dart';
import '../../buttons/app_icon_button.dart';
import '../../typography/app_text.dart';
import '../app_progress_indicator.dart';

class AppFeedbackCard extends StatefulWidget {
  const AppFeedbackCard({super.key, required this.notice, required this.cubit});
  final FeedbackNotice notice;
  final AppFeedbackCubit cubit;
  @override
  State<AppFeedbackCard> createState() => _FeedbackCardState();
}

class _FeedbackCardState extends State<AppFeedbackCard> {
  bool hovered = false, focused = false;
  void pause() => widget.cubit.pause(widget.notice.id, hovered || focused);
  @override
  Widget build(BuildContext context) {
    final n = widget.notice;
    final colors = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final (icon, color) = switch (n.kind) {
      FeedbackKind.success => (
        Icons.check_circle_outline,
        dark ? Colors.greenAccent : Colors.green.shade800,
      ),
      FeedbackKind.warning => (
        Icons.warning_amber_rounded,
        dark ? Colors.amberAccent : Colors.brown.shade700,
      ),
      FeedbackKind.error => (Icons.error_outline, colors.error),
      FeedbackKind.progress => (Icons.hourglass_top, colors.primary),
      FeedbackKind.info => (Icons.info_outline, colors.primary),
    };
    return MouseRegion(
      onEnter: (_) {
        hovered = true;
        pause();
      },
      onExit: (_) {
        hovered = false;
        pause();
      },
      child: Focus(
        onFocusChange: (value) {
          focused = value;
          pause();
        },
        child: Material(
          elevation: 6,
          color: colors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: color.withValues(alpha: .45)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(14, 8, 6, 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Icon(icon, color: color, size: 22),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Semantics(
                        liveRegion: true,
                        child: AppText(
                          n.message,
                          style: TextStyle(color: colors.onSurface),
                        ),
                      ),
                    ),
                    AppIconButton(
                      tooltip: MaterialLocalizations.of(context)
                          .closeButtonTooltip,
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: () => widget.cubit.dismiss(n.id),
                    ),
                  ],
                ),
                if (n.kind == FeedbackKind.progress)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: AppLinearProgressIndicator(
                      value:
                          MediaQuery.disableAnimationsOf(context) &&
                              n.progress == null
                          ? 0
                          : n.progress?.isFinite == true
                          ? n.progress!.clamp(0, 1)
                          : null,
                    ),
                  ),
                if (n.actionLabel != null && n.onAction != null)
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: AppButton.text(
                      onPressed: () {
                        widget.cubit.dismiss(n.id);
                        n.onAction!();
                      },
                      child: AppText(n.actionLabel!),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
