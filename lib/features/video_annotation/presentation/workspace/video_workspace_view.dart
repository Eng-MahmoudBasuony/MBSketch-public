import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../l10n/app_strings.dart';
import '../../../drawing/presentation/drawing_canvas/widgets/drawing_toolbar.dart';
import '../../domain/sessions/video_document_cubit.dart';
import 'video_selection_cubit.dart';
import '../../domain/sessions/video_playback_cubit.dart';
import '../../domain/video_media_session.dart';
import 'video_workspace_session.dart';
import '../../domain/video_annotation_document.dart';
import 'widgets/video_drawing_viewport.dart';
import '../widgets/video_transport.dart';
import '../timing_editor/video_timing_dialog.dart';
import '../geometry_editor/video_geometry_dialog.dart';
import 'widgets/video_tracking_target_menu.dart';
import '../../../design_system/presentation/buttons/app_icon_button.dart';
import '../../../design_system/presentation/feedback/app_progress_indicator.dart';
import '../../../design_system/presentation/typography/app_text.dart';
import 'widgets/video_annotation_list.dart';

part 'widgets/video_inspector.dart';
part 'widgets/video_workspace_header.dart';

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
        _VideoWorkspaceHeader(
          state: state,
          session: session,
          onTrackTarget: onTrackTarget,
          onReviewTarget: onReviewTarget,
          onAudio: onAudio,
          onLibrary: onLibrary,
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
            VideoMediaPhase.preparing => const AppLinearProgressIndicator(),
            VideoMediaPhase.failed => AppText(
              context.l10n.videoCouldNotPrepared,
            ),
          },
        ),
        if (state.document.annotationConflicts.isNotEmpty)
          AppText(context.l10n.reviewAnnotationTimingConflictsBeforeExporting),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final list = _VideoInspector(
                session: session,
                document: state.document,
                onInspect: onInspect,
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
