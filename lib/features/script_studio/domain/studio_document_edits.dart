import 'studio_document.dart';

extension StudioDocumentEdits on StudioDocument {
  StudioDocument retainingUsedAssets() {
    final usedIds = scenes
        .expand((s) => s.elements)
        .map((e) => e.assetId)
        .toSet();
    return copyWith(
      assets: {
        for (final entry in assets.entries)
          if (usedIds.contains(entry.key)) entry.key: entry.value,
      },
    );
  }

  StudioDocument? changingLayout(
    StudioScene scene,
    String layout,
    double aspectRatio,
  ) {
    if (!studioLayouts.contains(layout) || scene.layout == layout) {
      return null;
    }
    if (layout != 'free' && !scene.fitsBuiltInLayout) {
      return null;
    }
    final changed = composeStudioScene(
      StudioScene(
        title: scene.title,
        narration: scene.narration,
        visual: scene.visual,
        elements: scene.elements,
        layout: layout,
        links: scene.links,
      ),
      aspectRatio,
    );

    return _replaceScene(scene, changed);
  }

  /// One explicit replacement changes only its original scene. The active
  /// selection can move while a redraw awaits the illustration service.
  StudioDocument replacingAsset(
    StudioScene scene,
    int index,
    StudioAsset asset,
  ) {
    final elements = [...scene.elements];
    elements[index] = elements[index].withAsset(asset.id);

    final changed = StudioScene(
      title: scene.title,
      narration: scene.narration,
      visual: scene.visual,
      layout: scene.layout,
      links: scene.links,
      elements: elements,
    );

    return _replaceScene(scene, changed, asset);
  }

  StudioDocument _replaceScene(
    StudioScene scene,
    StudioScene changed, [
    StudioAsset? asset,
  ]) {
    final next = [...scenes];
    next[scenes.indexWhere((item) => item.id == scene.id)] = changed;
    return copyWith(
      scenes: next,
      assets: asset == null ? assets : {...assets, asset.id: asset},
      approved: {...approved}..remove(scene.id),
    );
  }

  StudioDocument sharingDrawing(StudioElement element, StudioAsset asset) {
    // Share the same geometry across repeated uses; placements remain independent.
    final nextScenes = [
      for (final s in scenes)
        s.withElements([
          for (final item in s.elements)
            !item.isText &&
                    item.concept == element.concept &&
                    item.assetId.isEmpty
                ? item.withAsset(asset.id)
                : item,
        ]),
    ];
    return copyWith(scenes: nextScenes, assets: {...assets, asset.id: asset});
  }
}
