import 'package:flutter/material.dart';

import 'app_feedback_cubit.dart';

export 'app_feedback_cubit.dart' show FeedbackKind;
import 'widgets/app_feedback_host.dart';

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
    overlay.insert(OverlayEntry(builder: (_) => AppFeedbackHost(cubit: cubit)));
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
