part of 'recent_projects.dart';

class _RecentProjectList extends StatelessWidget {
  const _RecentProjectList({
    required this.state,
    required this.indices,
    required this.visual,
    required this.canReveal,
    required this.previews,
    required this.cubit,
    required this.onOpen,
    required this.onAction,
    required this.filtered,
  });
  final RecentProjectsState state;
  final List<int> indices;
  final bool visual, canReveal, filtered;
  final ProjectPreviewService previews;
  final RecentProjectsCubit cubit;
  final ValueChanged<DoodleProject> onOpen;
  final void Function(BuildContext, String, DoodleProject, int, String?)
  onAction;
  @override
  Widget build(BuildContext context) {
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
        visual: visual,
        canReveal: canReveal,
        previews: previews,
        onOpen: () => onOpen(project),
        onAction: (action) => onAction(context, action, project, index, path),
      );
    }

    if (visual) {
      return RecentProjectsGrid(
        projects: state.projects,
        indices: indices,
        enabled: !state.busy && !filtered,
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
}
