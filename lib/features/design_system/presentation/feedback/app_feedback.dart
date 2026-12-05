import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'app_feedback_cubit.dart';
import '../buttons/app_button.dart';
import '../buttons/app_icon_button.dart';
import '../typography/app_text.dart';
import 'app_progress_indicator.dart';

export 'app_feedback_cubit.dart' show FeedbackKind;

/// Shared feedback for any route, including dialogs. Messages are localized by
/// the caller. Only the cards receive pointer input; the canvas stays usable.
abstract final class AppFeedback {
  static final _sessions = Expando<AppFeedbackCubit>();
  static AppFeedbackCubit? _session(BuildContext context) {
    if (!context.mounted) return null;
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return null;
    final existing = _sessions[overlay];
    if (existing != null && !existing.isClosed) return existing;
    final cubit = AppFeedbackCubit();
    _sessions[overlay] = cubit;
    overlay.insert(OverlayEntry(builder: (_) => _FeedbackHost(cubit: cubit)));
    return cubit;
  }

  static void show(
    BuildContext context,
    String message, {
    String? id,
    FeedbackKind kind = FeedbackKind.info,
    String? actionLabel,
    VoidCallback? onAction,
    double? progress,
  }) {
    if (!context.mounted) return;
    _session(context)?.show(
      FeedbackNotice(
        id: id ?? '${kind.name}:$message',
        message: message,
        kind: kind,
        actionLabel: actionLabel,
        onAction: onAction,
        progress: progress,
        persistent: MediaQuery.maybeOf(context)?.accessibleNavigation ?? false,
      ),
    );
  }

  static void dismiss(BuildContext context, String id) {
    if (!context.mounted) return;
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay != null) _sessions[overlay]?.dismiss(id);
  }
}

class _FeedbackHost extends StatefulWidget {
  const _FeedbackHost({required this.cubit});
  final AppFeedbackCubit cubit;
  @override
  State<_FeedbackHost> createState() => _FeedbackHostState();
}

class _FeedbackHostState extends State<_FeedbackHost> {
  @override
  void dispose() {
    widget.cubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<AppFeedbackCubit, List<FeedbackNotice>>(
        bloc: widget.cubit,
        builder: (context, notices) => notices.isEmpty
            ? const SizedBox.shrink()
            : Positioned(
                top: MediaQuery.paddingOf(context).top + 72,
                left: 16,
                right: 16,
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: 440,
                      maxHeight: MediaQuery.sizeOf(context).height * .4,
                    ),
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (final notice in notices)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: _FeedbackCard(
                                key: ValueKey(notice.id),
                                notice: notice,
                                cubit: widget.cubit,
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

class _FeedbackCard extends StatefulWidget {
  const _FeedbackCard({super.key, required this.notice, required this.cubit});
  final FeedbackNotice notice;
  final AppFeedbackCubit cubit;
  @override
  State<_FeedbackCard> createState() => _FeedbackCardState();
}

class _FeedbackCardState extends State<_FeedbackCard> {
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
