part of '../video_workspace_view.dart';

class _VideoInspector extends StatelessWidget {
  const _VideoInspector({
    required this.session,
    required this.document,
    required this.onInspect,
  });
  final VideoWorkspaceSession session;
  final VideoAnnotationDocument document;
  final ValueChanged<VideoAnnotation>? onInspect;
  @override
  Widget build(BuildContext context) =>
      BlocBuilder<VideoSelectionCubit, String?>(
        bloc: session.selection,
        builder: (context, selected) => VideoAnnotationList(
          selected: selected,
          onSelect: session.selection.select,
          document: document,
          onGeometry: (annotation) => unawaited(
            showVideoGeometryDialog(
              context,
              owner: session.document,
              annotation: annotation,
            ),
          ),
          onDelete: (annotation) => session.removeAnnotation(annotation.id),
          onInspect:
              onInspect ??
              (annotation) => unawaited(
                showVideoTimingDialog(
                  context,
                  owner: session.document,
                  annotation: annotation,
                ),
              ),
        ),
      );
}
