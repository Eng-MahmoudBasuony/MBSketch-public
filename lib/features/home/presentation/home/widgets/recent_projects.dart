import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../project_files/presentation/recent_projects/recent_projects_cubit.dart';
import '../../../../../core/document/domain/project.dart';
import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/feedback/app_feedback.dart';
import '../project_preview_service.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/buttons/app_icon_button.dart';
import '../../../../design_system/presentation/fields/app_text_field.dart';
import '../../../../design_system/presentation/typography/app_text.dart';

import 'recent_project_card.dart';
import 'recent_projects_grid.dart';

export 'project_preview.dart' show ProjectPreview;

class RecentProjects extends StatefulWidget {
  const RecentProjects({
    super.key,
    required this.cubit,
    required this.onOpen,
    required this.onReveal,
    this.canReveal = false,
    this.visualCards = false,
    this.resolvePreview,
    this.previewRevision,
  });
  final RecentProjectsCubit cubit;
  final Future<void> Function(DoodleProject) onOpen;
  final Future<void> Function(String) onReveal;
  final bool canReveal, visualCards;
  final Future<DoodleProject> Function(DoodleProject)? resolvePreview;
  final Future<String> Function(DoodleProject)? previewRevision;

  @override
  State<RecentProjects> createState() => _RecentProjectsState();
}

class _RecentProjectsState extends State<RecentProjects> {
  late final previews = ProjectPreviewService(
    resolve: (p) async => await widget.resolvePreview?.call(p) ?? p,
    revision: (p) async => await widget.previewRevision?.call(p) ?? '',
  );
  String query = '';
  RecentProjectsCubit get cubit => widget.cubit;
  bool get canReveal => widget.canReveal;
  Future<void> Function(DoodleProject) get onOpen => widget.onOpen;
  Future<void> Function(String) get onReveal => widget.onReveal;

  @override
  void dispose() {
    previews.close();
    super.dispose();
  }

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

  Widget _projectList(RecentProjectsState state, List<int> indices) {
    Widget itemBuilder(BuildContext context, int index) {
      final project = state.projects[index];
      final path = state.paths[project.id];
      return RecentProjectCard(
        key: ValueKey(project.id),
        project: project,
        path: path,
        index: index,
        count: state.projects.length,
        busy: state.busy,
        visual: widget.visualCards,
        canReveal: canReveal,
        previews: previews,
        onOpen: () => onOpen(project),
        onAction: (action) => _select(context, action, project, index, path),
      );
    }

    if (widget.visualCards) {
      return RecentProjectsGrid(
        projects: state.projects,
        indices: indices,
        enabled: !state.busy && query.isEmpty,
        itemBuilder: itemBuilder,
        onDrop: cubit.reorderById,
      );
    }
    return ReorderableListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      buildDefaultDragHandles: false,
      itemCount: state.projects.length,
      onReorderItem: cubit.reorder,
      onReorderStart: (_) => Tooltip.dismissAllToolTips(),
      proxyDecorator: (child, index, animation) => Material(
        elevation: 8,
        borderRadius: BorderRadius.circular(14),
        child: child,
      ),
      itemBuilder: itemBuilder,
    );
  }

  @override
  Widget build(BuildContext context) =>
      BlocConsumer<RecentProjectsCubit, RecentProjectsState>(
        bloc: cubit,
        listener: (context, state) {
          if (state.error.isNotEmpty) {
            AppFeedback.show(
              context,
              context.localizeMessage(state.error),
              id: 'recent-projects',
              kind: FeedbackKind.error,
            );
          }
        },
        builder: (context, state) {
          final indices = widget.visualCards
              ? [
                  for (var i = 0; i < state.projects.length; i++)
                    if (state.projects[i].title.toLowerCase().contains(query))
                      i,
                ]
              : const <int>[];
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: AppText(
                      context.l10n.recentProjects,
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ),
                  AppText.caption('${state.projects.length}'),
                  const SizedBox(width: 12),
                  AppIconButton(
                    tooltip: context.l10n.clearRecentProjects,
                    icon: const Icon(Icons.playlist_remove),
                    onPressed: state.busy || state.projects.isEmpty
                        ? null
                        : () => _remove(context, null),
                  ),
                ],
              ),
              if (widget.visualCards)
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 340),
                      child: AppTextField(
                        onChanged: (value) =>
                            setState(() => query = value.trim().toLowerCase()),
                        decoration: InputDecoration(
                          hintText: context.l10n.searchProjects,
                          prefixIcon: const Icon(Icons.search),
                        ),
                      ),
                    ),
                  ),
                ),
              if (widget.visualCards && query.isNotEmpty && indices.isEmpty)
                Padding(
                  padding: EdgeInsets.all(24),
                  child: AppText(context.l10n.noMatchingProjects),
                ),
              if (state.error.isNotEmpty)
                AppButton.textIcon(
                  onPressed: state.busy ? null : cubit.load,
                  icon: const Icon(Icons.refresh),
                  label: AppText(context.localizeMessage(state.error)),
                ),
              if (state.projects.isEmpty && state.error.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: AppText(
                    context.l10n.noRecentProjectsOpenProjectAddItHere,
                    textAlign: TextAlign.center,
                  ),
                ),
              _projectList(state, indices),
            ],
          );
        },
      );
}
