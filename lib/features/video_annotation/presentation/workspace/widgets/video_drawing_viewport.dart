import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../drawing/application/drawing_cubit.dart';
import '../../../../drawing/presentation/drawing_canvas/drawing_surface.dart';
import '../../../application/video_drawing_session.dart';
import '../../../application/video_workspace_session.dart';
import 'video_canvas_move_surface.dart';

/// Fits both texture and existing drawing surface to the same source rectangle.
/// Pointer drafts reuse the shared surface; committed ink uses the shared renderer.
class VideoDrawingViewport extends StatelessWidget {
  const VideoDrawingViewport({
    super.key,
    required this.session,
    required this.drawDuration,
    required this.annotationName,
    this.hold,
    this.exitDuration = Duration.zero,
  });
  final VideoWorkspaceSession session;
  final Duration drawDuration;
  final Duration? hold;
  final Duration exitDuration;
  final String annotationName;

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<VideoDrawingSession, VideoDrawingState>(
    bloc: session.editing,
    builder: (context, draft) {
      final source = session.document.state.document.source;
      final boardSize = Size(source.width.toDouble(), source.height.toDouble());
      return AspectRatio(
        aspectRatio: boardSize.aspectRatio,
        child: LayoutBuilder(
          builder: (context, constraints) =>
              BlocSelector<DrawingCubit, DrawingState, bool>(
                bloc: session.drawing,
                selector: (state) => state.enabled,
                builder: (context, enabled) => DrawingSurface(
                  cubit: session.drawing,
                  sceneId:
                      '${session.document.state.document.id}:${draft.scope}',
                  boardSize: boardSize,
                  fit: constraints.maxWidth / boardSize.width,
                  enabled: enabled && draft.anchor != null,
                  onStroke: (stroke) => session.editing.complete(
                    scope: draft.scope,
                    stroke: stroke,
                    drawDuration: drawDuration,
                    hold: hold,
                    exitDuration: exitDuration,
                    name: annotationName,
                  ),
                  child: VideoCanvasMoveSurface(session: session),
                ),
              ),
        ),
      );
    },
  );
}
