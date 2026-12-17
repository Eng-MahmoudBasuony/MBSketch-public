part of 'recent_projects.dart';

extension _RecentProjectActions on _RecentProjectsState {
  Future<void> _remove(BuildContext context, String? id) async {
    final owner = cubit;
    if (await owner.remove(id) && context.mounted) {
      AppFeedback.show(
        context,
        (id == null
            ? context.l10n.recentListClearedProjectFilesKept
            : context.l10n.removedRecentsProjectFileKept),
        id: 'recent-projects',
        kind: FeedbackKind.success,
        actionLabel: context.l10n.undo,
        onAction: () {
          owner.undo();
        },
      );
    }
  }

  Future<void> _select(
    BuildContext context,
    String action,
    DoodleProject project,
    int index,
    String? path,
  ) async {
    try {
      switch (action) {
        case 'open':
          await onOpen(project);
        case 'reveal':
          if (path != null) await onReveal(path);
        case 'copy':
          if (path != null) {
            await Clipboard.setData(ClipboardData(text: path));
            if (context.mounted) {
              AppFeedback.show(
                context,
                context.l10n.copiedClipboard,
                kind: FeedbackKind.success,
              );
            }
          }
        case 'up':
          await cubit.reorder(index, index - 1);
        case 'down':
          await cubit.reorder(index, index + 1);
        case 'remove':
          if (context.mounted) await _remove(context, project.id);
      }
    } catch (_) {
      if (context.mounted) {
        AppFeedback.show(
          context,
          (action == 'reveal'
              ? context
                    .l10n
                    .couldNotOpenProjectLocationFileMayHaveMovedInaccessible
              : context.l10n.couldNotCompleteProjectActionPleaseTryAgain),
          kind: FeedbackKind.error,
        );
      }
    }
  }
}
