import 'dart:convert';

import '../studio_document.dart';

bool canReuseStudioPlan(
  StudioDocument document,
  String script,
  String brief,
  int sceneCount,
) =>
    document.scenes.isNotEmpty &&
    (sceneCount == 0 || document.scenes.length == sceneCount) &&
    script == document.script &&
    brief == document.brief &&
    jsonEncode(document.nextDesign.toJson()) ==
        jsonEncode(document.design.toJson()) &&
    document.nextDesign.style == document.plannedStyle &&
    (document.profile?.artworkKey ?? document.design.style) ==
        document.drawingArtworkKey;

/// A candidate ID takes precedence over a same-concept fallback. For both
/// lookups preserve the first match so saved drawings outrank starter art.
StudioDocument prepareStudioPlan({
  required StudioDocument document,
  required Map<String, dynamic> response,
  required String script,
  required String brief,
  required int sceneCount,
  required double aspectRatio,
  required List<StudioAsset> candidates,
  required List<StudioAsset> available,
}) {
  final raw = checkedList(response['scenes'], 24);
  if (raw.isEmpty) throw const FormatException('Empty plan');
  if (sceneCount != 0 && raw.length != sceneCount) {
    throw const FormatException('Scene count mismatch');
  }

  final byId = <String, StudioAsset>{};
  for (final asset in candidates) {
    byId.putIfAbsent(asset.id, () => asset);
  }
  final byConcept = <String, StudioAsset>{};
  final key = document.profile?.artworkKey ?? document.nextDesign.style;
  for (final asset in available) {
    if (asset.artworkKey == key) {
      byConcept.putIfAbsent(asset.element.concept, () => asset);
    }
  }
  final assets = <String, StudioAsset>{};
  final scenes = <StudioScene>[];
  for (final value in raw) {
    final scene = composeStudioScene(
      StudioScene.fromJson(object(value), generated: true),
      aspectRatio,
    );
    final elements = <StudioElement>[];
    for (final e in scene.elements) {
      final chosen = byId[e.assetId] ?? byConcept[e.concept];
      if (!e.isText && chosen != null) {
        assets[chosen.id] = chosen;
        elements.add(e.withAsset(chosen.id));
      } else {
        elements.add(e.withAsset(''));
      }
    }
    scenes.add(scene.withElements(elements));
  }

  return StudioDocument(
    design: document.nextDesign,
    profile: document.profile,
    plannedProfile: document.profile,
    plannedStyle: document.nextDesign.style,
    script: script,
    brief: brief,
    inputScript: script,
    inputBrief: brief,
    summary: checkedText(response['summary'], 2000),
    scenes: scenes,
    assets: assets,
  );
}
