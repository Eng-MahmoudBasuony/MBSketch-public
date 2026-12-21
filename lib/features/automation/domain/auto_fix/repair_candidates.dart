import 'dart:ui';

import '../../../../core/document/domain/board_action.dart';
import '../../../../core/document/domain/project.dart';
import '../../../../core/rendering/graphic_transform.dart';
import '../../../../core/rendering/grip_track.dart';
import '../../../../core/rendering/timeline.dart';
import 'arrow_route.dart';
import 'diagram_grip.dart';
import 'label_placement.dart';
import 'occlusion_check.dart';
import 'wider_camera.dart';

typedef RepairCandidate = ({Scene scene, String action});

final class RepairTarget {
  RepairTarget._(
    this.plan,
    this.sceneNumber,
    this.code,
    this.layer,
    this.other,
    this.time,
  );
  final ScenePlan plan;
  final int sceneNumber;
  final String code;
  final int layer;
  final int? other;
  final double time;

  static RepairTarget? read(
    ScenePlan plan,
    Map<String, dynamic> issue,
    double origin,
  ) {
    final n = issue['layer'], code = issue['code'], k = issue['otherLayer'];
    bool valid(Object? value) =>
        value is int && value > 0 && value <= plan.graphics.length;
    if (!valid(n) || code is! String || k != null && !valid(k)) return null;
    final layer = plan.graphics[n - 1];
    if (layer.graphic.locked) return null;
    final seconds = issue['seconds'];
    if (seconds != null && (seconds is! num || !seconds.isFinite)) return null;
    final t = seconds == null
        ? layer.start + layer.duration / 2
        : (seconds as num).toDouble() - origin;
    if (t < -.001 || t > plan.duration + .001) return null;
    return RepairTarget._(
      plan,
      issue['scene'],
      code,
      n - 1,
      k == null ? null : k - 1,
      t.clamp(0.0, plan.duration),
    );
  }

  Iterable<RepairCandidate> candidates(Size size) sync* {
    final scene = plan.scene;
    final g = plan.graphics[layer].graphic;
    switch (code) {
      case 'textOverlap' || 'textOutsideBoard' || 'spacing':
        final obstacle = other == null ? null : plan.graphics[other!].graphic;
        for (final candidate in placeLabel(scene, g, obstacle, size, code)) {
          yield (scene: candidate, action: 'moveLabel');
        }
      case 'occlusion':
        for (final option in [diagramGrip(scene), protectInk(scene)]) {
          if (option != null) yield (scene: option, action: 'protectInk');
        }
      case 'arrow':
        for (final candidate in routeArrow(scene, g, size)) {
          yield (scene: candidate, action: 'rerouteArrow');
        }
      case 'framing' ||
          'croppedCaption' ||
          'tipOutsideFrame' ||
          'rapidTipTravel' ||
          'handMotion':
        if (scene.sourceJson[predictiveGripKey] != true) return;
        if (code == 'framing' && _visible(plan, size)) return;
        if (!g.carried && time + .001 < plan.graphics[layer].start) return;
        final captions = [
          if (code == 'croppedCaption')
            for (final item in plan.graphics)
              if (item.graphic.text != null &&
                  item.playbackEnd <= time + .001 &&
                  item.graphic.rotation == 0)
                item.graphic.rect,
        ];
        for (final candidate in widenFocus(
          scene,
          time,
          size,
          captions: captions,
        )) {
          yield (scene: candidate, action: 'widenFocus');
        }
    }
  }

  // The composition preflight flags a label at its start. Compare near
  // completion so both images include the label, even without a scene hold.
  double get comparisonTime {
    if (code != 'textOverlap' && code != 'textOutsideBoard') return time;
    final item = plan.graphics[layer];
    return item.start + item.duration * .95;
  }

  bool _visible(ScenePlan scene, Size size) {
    final view = gripViewport(scene, size, comparisonTime).inflate(.5);
    final box = graphicBounds(scene.graphics[layer].graphic);
    return view.intersect(box) == box;
  }

  // A subsequent adjustment must not put this label or subject back
  // outside the camera. Occlusion evidence is valid for one pose only.
  bool preserved(ScenePlan next, Size size) => switch (code) {
    'spacing' ||
    'textOverlap' ||
    'textOutsideBoard' ||
    'framing' => _visible(next, size),
    'occlusion' => false,
    _ => true,
  };

  bool improves(
    ScenePlan next,
    Size size,
    Map<String, Object> old,
    Map<String, Object> fresh,
  ) {
    if (!preserved(next, size)) return false;
    if (code == 'framing' || code == 'spacing' || code == 'arrow') return true;
    final check = code == 'handMotion' ? 'rapidTipTravel' : code;
    bool present(Map<String, Object> report) => (report['issues'] as List).any(
      (f) =>
          f['scene'] == sceneNumber &&
          f['layer'] == layer + 1 &&
          f['code'] == check,
    );
    return present(old) && !present(fresh);
  }
}
