import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';

import '../document/domain/board_action.dart';
import 'board_motion.dart';
import 'ink_hand_painter.dart';
import 'hand_clearance.dart';
import 'hand_contact.dart';
import 'hand_passage.dart';
import 'hand_framing.dart';
import 'grip_track.dart';
import 'grip_footprint.dart';
import '../document/domain/image_element.dart';
import '../document/domain/project.dart';
import 'artwork.dart';
import 'artwork_placement.dart';
import 'board_background_painter.dart';
import 'color_painter.dart';
import 'contour_ink.dart' show pressureInkKey;
import 'export_timeline.dart';
import 'explanation/explanation_track.dart';
import 'graphic_transform.dart';
import 'stroke_reveal.dart';
import 'timeline.dart';
import 'trace_finish.dart';
export 'ink_hand_painter.dart' show InkHandPose;

part 'drawing_interval.dart';
part 'ink_frame.dart';
part 'scene_painter.dart';
part 'project_painter.dart';
part 'scene_playback.dart';
part 'layer_painter.dart';
part 'stroke_painter.dart';
part 'entrance_painter.dart';

class DoodleRenderer {
  const DoodleRenderer(this.store);
  final ArtworkStore store;
  static const contourInkPhaseEnd = .8;
  static const contourFillPhaseLength = .2;

  /// Drawing activity follows the same entrance/artwork branches as paintInk.
  static ({double start, double end})? drawingInterval(
    ProjectSettings settings,
    GraphicPlan plan,
  ) => _drawingInterval(settings, plan);

  void paintProject(
    Canvas canvas,
    Size output,
    ProjectPlan plan,
    double time, {
    bool hideHand = false,
    ExportSample? exportSample,
    bool usePreviewCache = true,
  }) {
    _paintProject(
      canvas,
      output,
      plan,
      time,
      hideHand: hideHand,
      exportSample: exportSample,
      usePreviewCache: usePreviewCache,
    );
  }

  /// [completedArtwork] is for editor framing auditions: camera time still
  /// advances, while artwork is fully revealed. Playback/export keep it false.
  void paintScene(
    Canvas canvas,
    ProjectSettings settings,
    ScenePlan scene,
    double time, {
    bool editing = false,
    bool completedArtwork = false,
    bool showHand = true,
    bool usePreviewCache = true,
  }) {
    _paintScene(
      canvas,
      settings,
      scene,
      time,
      editing,
      completedArtwork,
      showHand,
      usePreviewCache,
    );
  }

  /// Shared ink, exits and hand only. The caller owns the background, viewport
  /// and camera/target transform. Plans must be prepared before rendering.
  InkHandPose? paintInk(
    Canvas canvas,
    ProjectSettings settings,
    Iterable<GraphicPlan> graphics,
    double time, {
    ExplanationTrack? explanation,
    bool editing = false,
    bool completedArtwork = false,
    bool showHand = true,
    bool usePreviewCache = true,
  }) {
    return _paintLayers(
      canvas,
      settings,
      graphics,
      time,
      explanation: explanation,
      editing: editing,
      completedArtwork: completedArtwork,
      showHand: showHand,
      usePreviewCache: usePreviewCache,
    );
  }

  /// Paint the prepared ink endpoint after all annotation layers. The caller
  /// applies its target transform to both ink and hand; geometry is shared with
  /// scene playback rather than reconstructed by video presentation code.
  void paintHand(Canvas canvas, ProjectSettings settings, InkHandPose pose) =>
      paintInkHand(canvas, store, settings, pose);

  Future<ui.Image> frame(
    ProjectPlan plan,
    double t, {
    double? scale,
    bool hideHand = false,
    ExportSample? exportSample,
  }) => _frame(
    plan,
    t,
    scale: scale,
    hideHand: hideHand,
    exportSample: exportSample,
  );
}
