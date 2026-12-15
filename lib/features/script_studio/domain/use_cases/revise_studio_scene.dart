import '../studio_document.dart';

/// Preserve other scenes and approvals while resolving the revised artwork.
StudioDocument reviseStudioScene({
  required StudioScene scene,
  required StudioDocument document,
  required List<StudioAsset> availableAssets,
  required double aspectRatio,
  required Map<String, dynamic> result,
}) {
  final raw = checkedList(result['scenes'], 1);
  if (raw.length != 1) throw const FormatException('Expected one scene');
  final proposed = composeStudioScene(
    StudioScene.fromJson(object(raw.single), generated: true),
    aspectRatio,
  );
  final assets = {...document.assets};
  final elements = <StudioElement>[];
  for (final e in proposed.elements) {
    final choices = [
      ...assets.values,
      ...availableAssets,
    ].where((a) => a.artworkKey == document.drawingArtworkKey);
    final a =
        choices.where((a) => a.id == e.assetId).firstOrNull ??
        choices.where((a) => a.element.concept == e.concept).firstOrNull;
    if (a != null && !e.isText) {
      assets[a.id] = a;
      elements.add(e.withAsset(a.id));
    } else {
      elements.add(e.withAsset(''));
    }
  }
  final scenes = [...document.scenes];
  final index = scenes.indexWhere((s) => s.id == scene.id);
  scenes[index] = StudioScene(
    title: proposed.title,
    narration: proposed.narration,
    visual: proposed.visual,
    layout: proposed.layout,
    links: proposed.links,
    elements: elements,
  );

  return document.copyWith(
    scenes: scenes,
    assets: assets,
    approved: {...document.approved}..remove(scene.id),
  );
}
