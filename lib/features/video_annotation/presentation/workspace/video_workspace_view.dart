import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../l10n/app_strings.dart';
import '../../../drawing/presentation/drawing_canvas/widgets/drawing_toolbar.dart';
import '../../application/video_document_cubit.dart';
import '../../application/video_selection_cubit.dart';
import '../../application/video_playback_cubit.dart';
import '../../application/video_media_session.dart';
import '../../application/video_workspace_session.dart';
import '../../domain/video_annotation_document.dart';
import 'widgets/video_drawing_viewport.dart';
import '../widgets/video_transport.dart';
import '../timing_editor/video_timing_dialog.dart';
import '../geometry_editor/video_geometry_dialog.dart';
import 'widgets/video_tracking_target_menu.dart';

/// Borrowed workspace body. The route owns the session, file grants and async
/// commands; the inspector callback opens an independently owned edit draft.
/// Native clock changes repaint the viewport/transport without rebuilding this
/// document list or the shared toolbar.
class VideoWorkspaceView extends StatelessWidget {
  const VideoWorkspaceView({
    super.key,
    required this.session,
    required this.drawDuration,
    required this.annotationName,
    this.onInspect,
    this.onTrackTarget,
    this.onReviewTarget,
    this.onAudio,
    this.onLibrary,
  });
  final VideoWorkspaceSession session;
  final Duration drawDuration;
  final String annotationName;
  final ValueChanged<VideoAnnotation>? onInspect;
  final VoidCallback? onTrackTarget;
  final ValueChanged<String>? onReviewTarget;
  final VoidCallback? onAudio;
  final VoidCallback? onLibrary;
  // Enough width for an annotation label and its timing; narrow windows stack
  // the same list instead of squeezing the source viewport.
  static const inspectorWidth = 280.0;
  static const horizontalLayoutMinimum = 760.0;
  // Shared toolbar reveals stroke controls for drawing tools. Reserve one
  // accessible row so switching tools never shifts the native video rectangle.
  static const toolbarRowHeight = 64.0;

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<VideoDocumentCubit, VideoDocumentState>(
    bloc: session.document,
    builder: (context, state) => Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                state.document.title,
                style: Theme.of(context).textTheme.titleLarge,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (onTrackTarget != null)
              BlocSelector<VideoPlaybackCubit, VideoPlaybackState, bool>(
                bloc: session.media.playback,
                selector: (state) => state.phase == VideoPlaybackPhase.paused,
                builder: (context, paused) => IconButton(
                  tooltip: context.tr('Select tracking target'),
                  onPressed: paused ? onTrackTarget : null,
                  icon: const Icon(Icons.track_changes),
                ),
              ),
            if (onReviewTarget != null && state.document.targets.isNotEmpty)
              BlocSelector<VideoPlaybackCubit, VideoPlaybackState, bool>(
                bloc: session.media.playback,
                selector: (state) => state.phase == VideoPlaybackPhase.paused,
                builder: (context, paused) => VideoTrackingTargetMenu(
                  document: state.document,
                  enabled: paused,
                  onReview: onReviewTarget!,
                ),
              ),
            if (onAudio != null)
              IconButton(
                tooltip: context.tr('Video audio'),
                onPressed: onAudio,
                icon: const Icon(Icons.audio_file_outlined),
              ),
            if (onLibrary != null)
              BlocSelector<VideoPlaybackCubit, VideoPlaybackState, bool>(
                bloc: session.media.playback,
                selector: (state) => state.phase == VideoPlaybackPhase.paused,
                builder: (context, paused) => IconButton(
                  tooltip: context.tr('Add a library annotation'),
                  onPressed: paused ? onLibrary : null,
                  icon: const Icon(Icons.collections_outlined),
                ),
              ),
            IconButton(
              tooltip: context.tr('Undo'),
              onPressed: state.canUndo ? session.document.undo : null,
              icon: const Icon(Icons.undo),
            ),
            IconButton(
              tooltip: context.tr('Redo'),
              onPressed: state.canRedo ? session.document.redo : null,
              icon: const Icon(Icons.redo),
            ),
          ],
        ),
        SizedBox(
          height:
              toolbarRowHeight *
              math.max(1.0, MediaQuery.textScalerOf(context).scale(14) / 14),
          child: Center(child: DrawingToolbar(cubit: session.drawing)),
        ),
        BlocBuilder<VideoMediaSession, VideoMediaState>(
          bloc: session.media,
          builder: (context, state) => switch (state.phase) {
            VideoMediaPhase.idle ||
            VideoMediaPhase.ready => const SizedBox.shrink(),
            VideoMediaPhase.preparing => const LinearProgressIndicator(),
            VideoMediaPhase.failed => Text(
              context.tr('Video could not be prepared.'),
            ),
          },
        ),
        if (state.document.annotationConflicts.isNotEmpty)
          Text(
            context.tr('Review annotation timing conflicts before exporting.'),
          ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final list = BlocBuilder<VideoSelectionCubit, String?>(
                bloc: session.selection,
                builder: (context, selected) => _Annotations(
                  selected: selected,
                  onSelect: session.selection.select,
                  document: state.document,
                  onGeometry: (annotation) => unawaited(
                    showVideoGeometryDialog(
                      context,
                      owner: session.document,
                      annotation: annotation,
                    ),
                  ),
                  onDelete: (annotation) =>
                      session.removeAnnotation(annotation.id),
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
              final viewport = LayoutBuilder(
                builder: (context, space) {
                  final source = state.document.source;
                  final width = math.min(
                    space.maxWidth,
                    space.maxHeight * source.width / source.height,
                  );
                  return Center(
                    child: SizedBox(
                      width: width,
                      child: VideoDrawingViewport(
                        session: session,
                        drawDuration: drawDuration,
                        annotationName: annotationName,
                      ),
                    ),
                  );
                },
              );
              return constraints.maxWidth >= horizontalLayoutMinimum
                  ? Row(
                      children: [
                        Expanded(child: viewport),
                        SizedBox(width: inspectorWidth, child: list),
                      ],
                    )
                  : Column(
                      children: [
                        Expanded(child: viewport),
                        SizedBox(
                          height: constraints.maxHeight * .3,
                          child: list,
                        ),
                      ],
                    );
            },
          ),
        ),
        VideoTransport(playback: session.media.playback),
      ],
    ),
  );
}

enum _AnnotationAction { timing, geometry, delete }

class _Annotations extends StatelessWidget {
  const _Annotations({
    required this.document,
    required this.selected,
    required this.onSelect,
    required this.onInspect,
    required this.onGeometry,
    required this.onDelete,
  });
  final VideoAnnotationDocument document;
  final String? selected;
  final ValueChanged<String> onSelect;
  final ValueChanged<VideoAnnotation> onInspect, onGeometry, onDelete;
  @override
  Widget build(BuildContext context) => ListView.builder(
    itemCount: document.annotations.length,
    itemBuilder: (context, index) {
      final annotation = document.annotations[index];
      return ListTile(
        key: ValueKey(annotation.id),
        selected: selected == annotation.id,
        title: Text(
          annotation.graphic.name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: PopupMenuButton<_AnnotationAction>(
          tooltip: context.tr('Annotation properties'),
          enabled: !annotation.graphic.locked,
          onSelected: (action) {
            switch (action) {
              case _AnnotationAction.timing:
                onInspect(annotation);
              case _AnnotationAction.geometry:
                onGeometry(annotation);
              case _AnnotationAction.delete:
                onDelete(annotation);
            }
          },
          itemBuilder: (context) => [
            PopupMenuItem(
              value: _AnnotationAction.timing,
              child: Text(context.tr('Annotation timing')),
            ),
            PopupMenuItem(
              value: _AnnotationAction.geometry,
              child: Text(context.tr('Annotation position and size')),
            ),
            PopupMenuItem(
              value: _AnnotationAction.delete,
              child: Text(context.tr('Delete annotation')),
            ),
          ],
        ),
        onTap: () {
          onSelect(annotation.id);
          onInspect(annotation);
        },
      );
    },
  );
}
