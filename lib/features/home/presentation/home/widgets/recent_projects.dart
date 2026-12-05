import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../project_files/application/recent_projects_cubit.dart';
import '../../../../../core/document/domain/project.dart';
import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/feedback/app_feedback.dart';
import '../../../../design_system/presentation/menus/app_menu.dart';
import '../../../application/project_preview_service.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/buttons/app_icon_button.dart';
import '../../../../design_system/presentation/fields/app_text_field.dart';
import '../../../../design_system/presentation/images/app_image.dart';
import '../../../../design_system/presentation/typography/app_text.dart';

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
    if (await cubit.remove(id) && context.mounted) {
      AppFeedback.show(
        context,
        (id == null
            ? context.l10n.recentListClearedProjectFilesKept
            : context.l10n.removedRecentsProjectFileKept),
        id: 'recent-projects',
        kind: FeedbackKind.success,
        actionLabel: context.l10n.undo,
        onAction: () {
          cubit.undo();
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

  Widget _projectList(
    RecentProjectsState state, {
    required bool shrinkWrap,
    required ScrollPhysics physics,
    required bool buildDefaultDragHandles,
    required int itemCount,
    required void Function(int, int) onReorderItem,
    required void Function(int) onReorderStart,
    required Widget Function(Widget, int, Animation<double>) proxyDecorator,
    required Widget Function(BuildContext, int) itemBuilder,
  }) {
    if (!widget.visualCards) {
      return ReorderableListView.builder(
        shrinkWrap: shrinkWrap,
        physics: physics,
        buildDefaultDragHandles: buildDefaultDragHandles,
        itemCount: itemCount,
        onReorderItem: onReorderItem,
        onReorderStart: onReorderStart,
        proxyDecorator: proxyDecorator,
        itemBuilder: itemBuilder,
      );
    }
    final indices = [
      for (var i = 0; i < state.projects.length; i++)
        if (state.projects[i].title.toLowerCase().contains(query)) i,
    ];
    return LayoutBuilder(
      builder: (context, box) {
        final columns = box.maxWidth >= 1060
            ? 3
            : box.maxWidth >= 650
            ? 2
            : 1;
        final width = (box.maxWidth - (columns - 1) * 16) / columns;
        return Wrap(
          spacing: 16,
          runSpacing: 12,
          children: [
            for (final index in indices)
              SizedBox(
                width: width,
                child: DragTarget<String>(
                  onWillAcceptWithDetails: (details) =>
                      !state.busy &&
                      query.isEmpty &&
                      details.data != state.projects[index].id,
                  onAcceptWithDetails: (details) {
                    final current = cubit.state.projects;
                    final from = current.indexWhere(
                      (p) => p.id == details.data,
                    );
                    final to = current.indexWhere(
                      (p) => p.id == state.projects[index].id,
                    );
                    if (from >= 0 && to >= 0 && !cubit.state.busy) {
                      cubit.reorder(from, to);
                    }
                  },
                  builder: (context, candidates, rejected) =>
                      LongPressDraggable<String>(
                        data: state.projects[index].id,
                        maxSimultaneousDrags: state.busy || query.isNotEmpty
                            ? 0
                            : 1,
                        onDragStarted: Tooltip.dismissAllToolTips,
                        feedback: Material(
                          color: Colors.transparent,
                          child: SizedBox(
                            width: width,
                            child: itemBuilder(context, index),
                          ),
                        ),
                        childWhenDragging: Opacity(
                          opacity: .4,
                          child: itemBuilder(context, index),
                        ),
                        child: itemBuilder(context, index),
                      ),
                ),
              ),
          ],
        );
      },
    );
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocConsumer<RecentProjectsCubit, RecentProjectsState>(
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
    builder: (context, state) => Column(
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
        if (widget.visualCards &&
            query.isNotEmpty &&
            !state.projects.any((p) => p.title.toLowerCase().contains(query)))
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
        _projectList(
          state,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          buildDefaultDragHandles: false,
          itemCount: state.projects.length,
          onReorderItem: (from, to) {
            cubit.reorder(from, to);
          },
          onReorderStart: (_) => Tooltip.dismissAllToolTips(),
          proxyDecorator: (child, index, animation) => Material(
            elevation: 8,
            borderRadius: BorderRadius.circular(14),
            child: child,
          ),
          itemBuilder: (context, index) {
            final project = state.projects[index],
                path = state.paths[state.projects[index].id];
            PopupMenuItem<String> item(
              String value,
              String text,
              IconData icon, {
              bool enabled = true,
            }) => PopupMenuItem(
              value: value,
              enabled: enabled,
              child: Row(
                children: [
                  Icon(icon, size: 19),
                  const SizedBox(width: 12),
                  Expanded(child: AppText(context.localizeMessage(text))),
                ],
              ),
            );
            final tile = ListTile(
              contentPadding: const EdgeInsetsDirectional.fromSTEB(16, 6, 8, 6),
              leading: const Icon(Icons.description_outlined),
              title: AppText(
                project.title,
                textDirection: TextDirection.ltr,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Tooltip(
                message: path ?? context.l10n.localProjectSnapshot,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppText(
                      context.l10n.sceneCount(project.scenes.length),
                      maxLines: 1,
                    ),
                    AppText(
                      path ?? context.l10n.localProjectSnapshot,
                      textDirection: path == null ? null : TextDirection.ltr,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              onTap: state.busy ? null : () => onOpen(project),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!widget.visualCards)
                    ReorderableDragStartListener(
                      index: index,
                      enabled: !state.busy,
                      child: Tooltip(
                        message: context.l10n.dragReorder,
                        child: const Padding(
                          padding: EdgeInsets.all(10),
                          child: Icon(Icons.drag_indicator, size: 20),
                        ),
                      ),
                    ),
                  if (!state.busy)
                    AppMenuButton<String>(
                      tooltip: context.l10n.projectActions,
                      icon: const Icon(Icons.more_horiz),
                      onSelected: (action) =>
                          _select(context, action, project, index, path),
                      itemBuilder: (_) => [
                        item('open', 'Open Project', Icons.folder_open),
                        item(
                          'reveal',
                          'Show in Finder',
                          Icons.folder_outlined,
                          enabled: canReveal && path != null,
                        ),
                        item(
                          'copy',
                          'Copy file path',
                          Icons.copy,
                          enabled: path != null,
                        ),
                        const PopupMenuDivider(),
                        item(
                          'up',
                          'Move up',
                          Icons.arrow_upward,
                          enabled: index > 0,
                        ),
                        item(
                          'down',
                          'Move down',
                          Icons.arrow_downward,
                          enabled: index < state.projects.length - 1,
                        ),
                        const PopupMenuDivider(),
                        item(
                          'remove',
                          'Remove from recents',
                          Icons.remove_circle_outline,
                        ),
                      ],
                    ),
                ],
              ),
            );
            final card = Card(
              key: ValueKey(project.id),
              elevation: 0,
              margin: const EdgeInsets.symmetric(vertical: 4),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: widget.visualCards
                  ? Column(
                      children: [
                        ProjectPreview(
                          project: project,
                          service: previews,
                          onOpen: state.busy ? null : () => onOpen(project),
                        ),
                        tile,
                      ],
                    )
                  : tile,
            );
            return card;
          },
        ),
      ],
    ),
  );
}

/// Loads once per immutable snapshot; late results stay with their request.
class ProjectPreview extends StatefulWidget {
  const ProjectPreview({
    super.key,
    required this.project,
    required this.service,
    this.onOpen,
  });
  final DoodleProject project;
  final ProjectPreviewService service;
  final VoidCallback? onOpen;
  @override
  State<ProjectPreview> createState() => _ProjectPreviewState();
}

class _ProjectPreviewState extends State<ProjectPreview> {
  Future<Uint8List?>? image;
  ScrollPosition? position;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = Scrollable.maybeOf(context)?.position;
    if (position != next) {
      position?.removeListener(_onScroll);
      position = next;
      position?.addListener(_onScroll);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkVisible());
  }

  void _onScroll() {
    widget.service.noteScroll();
    _checkVisible();
  }

  void _checkVisible() {
    if (!mounted || image != null) return;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    final top = box.localToGlobal(Offset.zero).dy;
    if (top + box.size.height <= 0 ||
        top >= MediaQuery.sizeOf(context).height) {
      return;
    }
    final request = widget.service.load(widget.project);
    setState(() {
      image = request;
    });
  }

  @override
  void didUpdateWidget(ProjectPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.project, widget.project) ||
        oldWidget.service != widget.service) {
      image = null;
      WidgetsBinding.instance.addPostFrameCallback((_) => _checkVisible());
    }
  }

  @override
  void dispose() {
    position?.removeListener(_onScroll);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 2.6,
    child: Material(
      color: Theme.of(context).colorScheme.surfaceContainer,
      child: InkWell(
        onTap: widget.onOpen,
        child: FutureBuilder<Uint8List?>(
          future: image,
          builder: (context, snapshot) =>
              snapshot.connectionState == ConnectionState.done &&
                  snapshot.hasData
              ? AppImage.memory(
                  snapshot.data!,
                  fit: BoxFit.contain,
                  gaplessPlayback: false,
                  excludeFromSemantics: true,
                )
              : Center(
                  child: Icon(
                    snapshot.hasError
                        ? Icons.broken_image_outlined
                        : Icons.description_outlined,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
        ),
      ),
    ),
  );
}
