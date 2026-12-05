import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/document/domain/project_json_values.dart' show newId;
import '../../../../l10n/app_strings.dart';
import '../../../drawing/application/drawing_cubit.dart';
import '../../../drawing/domain/drawing_stroke.dart';
import '../../../drawing/presentation/drawing_canvas/drawing_surface.dart';
import '../../application/video_playback_cubit.dart';
import '../../application/video_target_draft.dart';
import 'video_target_selection_cubit.dart';
import '../../application/video_workspace_session.dart';
import '../../domain/tracking_region.dart';
import '../../domain/video_annotation_document.dart';
import '../widgets/video_ink_viewport.dart';
import '../widgets/video_dialog_viewport.dart';
import '../../../design_system/presentation/buttons/app_button.dart';
import '../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../design_system/presentation/typography/app_text.dart';

/// Selects geometry on the exact paused image. Returning a draft does not commit
/// a target: analysis/review still belongs to an independently owned session.
Future<VideoTargetDraft?> showVideoTargetSelectionDialog(
  BuildContext context, {
  required VideoWorkspaceSession session,
  String? annotationId,
}) async {
  final frame = session.media.playback.state;
  if (frame.phase != VideoPlaybackPhase.paused ||
      frame.frame == null ||
      !identical(frame.source, session.document.state.document.source)) {
    return null;
  }
  if (annotationId != null) {
    final matches = session.document.state.document.annotations.where(
      (item) => item.id == annotationId,
    );
    if (matches.length != 1 ||
        matches.single.graphic.locked ||
        matches.single.targetId != null) {
      return null;
    }
  }
  return showDialog<VideoTargetDraft>(
    context: context,
    builder: (_) => _TargetSelectionDialog(
      session: session,
      frame: frame.frame!.presentationTime,
      annotationId: annotationId,
    ),
  );
}

class _TargetSelectionDialog extends StatefulWidget {
  const _TargetSelectionDialog({
    required this.session,
    required this.frame,
    this.annotationId,
  });
  final VideoWorkspaceSession session;
  final Duration frame;
  final String? annotationId;
  @override
  State<_TargetSelectionDialog> createState() => _TargetSelectionDialogState();
}

class _TargetSelectionDialogState extends State<_TargetSelectionDialog> {
  late final selection = VideoTargetSelectionCubit(
    widget.session.document.state.document.source,
  );
  late final drawing = DrawingCubit()..choose(DrawingTool.rectangle);
  VideoAnnotation? originalLink;
  bool stale = false;
  @override
  void initState() {
    super.initState();
    if (widget.annotationId != null) {
      originalLink = widget.session.document.state.document.annotations
          .where((item) => item.id == widget.annotationId)
          .single;
    }
  }

  bool get validFrame {
    final media = widget.session.media.playback.state;
    return media.phase == VideoPlaybackPhase.paused &&
        media.frame?.presentationTime == widget.frame &&
        identical(media.source, selection.source) &&
        identical(
          widget.session.document.state.document.source,
          selection.source,
        );
  }

  @override
  void dispose() {
    drawing.close();
    selection.close();
    super.dispose();
  }

  void confirm() {
    if (!validFrame ||
        selection.state.target == null ||
        selection.state.error != null) {
      return;
    }
    if (originalLink != null &&
        !widget.session.document.state.document.annotations.any(
          (item) => identical(item, originalLink),
        )) {
      setState(() => stale = true);
      return;
    }
    Navigator.of(context).pop(
      VideoTargetDraft(
        document: widget.session.document.state.document,
        targetId: newId(),
        displayedFrame: widget.frame,
        region: selection.state.target!,
        viewport: selection.state.viewport,
        annotationId: widget.annotationId,
      ),
    );
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocSelector<VideoPlaybackCubit, VideoPlaybackState, bool>(
    bloc: widget.session.media.playback,
    selector: (_) => validFrame,
    builder: (context, valid) =>
        BlocBuilder<VideoTargetSelectionCubit, VideoTargetSelectionState>(
          bloc: selection,
          builder: (context, state) => AppDialog.alert(
            title: AppText(context.l10n.selectTrackingTarget),
            content: SizedBox(
              width: 800,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AppText(
                      context
                          .l10n
                          .drawBoxAroundTargetSetContentAreaExcludeFixedToolbars,
                    ),
                    SegmentedButton<VideoSelectionArea>(
                      segments: [
                        ButtonSegment(
                          value: VideoSelectionArea.target,
                          label: AppText(context.l10n.trackingTarget),
                        ),
                        ButtonSegment(
                          value: VideoSelectionArea.viewport,
                          label: AppText(context.l10n.contentArea),
                        ),
                      ],
                      selected: {state.area},
                      onSelectionChanged: (values) {
                        drawing.cancel();
                        selection.choose(values.single);
                      },
                    ),
                    VideoDialogViewport(
                      aspectRatio:
                          selection.source.width / selection.source.height,
                      child: LayoutBuilder(
                        builder: (context, constraints) => DrawingSurface(
                          cubit: drawing,
                          sceneId:
                              '${selection.source.fingerprint}:${widget.frame.inMicroseconds}:$valid:${state.area.name}',
                          boardSize: Size(
                            selection.source.width.toDouble(),
                            selection.source.height.toDouble(),
                          ),
                          fit: constraints.maxWidth / selection.source.width,
                          enabled: valid,
                          onStroke: (stroke) {
                            if (validFrame) selection.select(stroke);
                          },
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              VideoInkViewport(
                                playback: widget.session.media.playback,
                                ink: widget.session.ink,
                                renderer: widget.session.renderer,
                              ),
                              IgnorePointer(
                                child: CustomPaint(
                                  painter: _RegionsPainter(
                                    sourceSize: Size(
                                      selection.source.width.toDouble(),
                                      selection.source.height.toDouble(),
                                    ),
                                    target: state.target,
                                    viewport: state.viewport,
                                    targetColor: Theme.of(context)
                                        .colorScheme
                                        .primary,
                                    viewportColor: Theme.of(context)
                                        .colorScheme
                                        .secondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (stale)
                      AppText(
                        context.l10n.annotationVideoChangedReopenProperties,
                      ),
                    if (!valid)
                      AppText(context.l10n.pauseOnSelectedFrameContinue),
                    if (state.error != null)
                      AppText(
                        switch (state.error!) {
                          VideoSelectionError.tooSmall =>
                            context.l10n.selectLargerTargetArea,
                          VideoSelectionError.targetOutsideViewport =>
                            context.l10n.contentAreaMustContainTarget,
                        },
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            actions: [
              AppButton.text(
                onPressed: () => Navigator.of(context).pop(),
                child: AppText(context.l10n.cancel),
              ),
              AppButton.primary(
                onPressed:
                    valid &&
                        !stale &&
                        state.target != null &&
                        state.error == null
                    ? confirm
                    : null,
                child: AppText(context.l10n.reviewTracking),
              ),
            ],
          ),
        ),
  );
}

class _RegionsPainter extends CustomPainter {
  _RegionsPainter({
    required this.sourceSize,
    required this.target,
    required this.viewport,
    required this.targetColor,
    required this.viewportColor,
  });
  final Size sourceSize;
  final TrackingRegion? target;
  final TrackingRegion viewport;
  final Color targetColor, viewportColor;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    Rect rect(TrackingRegion region) => Rect.fromLTWH(
      region.x / sourceSize.width * size.width,
      region.y / sourceSize.height * size.height,
      region.width / sourceSize.width * size.width,
      region.height / sourceSize.height * size.height,
    );
    canvas.drawRect(rect(viewport), paint..color = viewportColor);
    if (target != null) {
      canvas.drawRect(rect(target!), paint..color = targetColor);
    }
  }

  @override
  bool shouldRepaint(covariant _RegionsPainter old) =>
      !identical(target, old.target) ||
      !identical(viewport, old.viewport) ||
      sourceSize != old.sourceSize ||
      targetColor != old.targetColor ||
      viewportColor != old.viewportColor;
}
