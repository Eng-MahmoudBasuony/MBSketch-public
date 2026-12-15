import 'dart:convert';
import 'dart:ui';

import '../../../../core/rendering/artwork.dart';
import '../studio_document.dart';

/// Returns null for unchanged settings. Only affected text scenes lose approval.
Future<StudioDocument?> prepareStudioDesign({
  required StudioDocument old,
  required StudioDesign design,
  required ArtworkStore artworks,
  required Size size,
}) async {
  design = StudioDesign.fromJson(design.toJson());

  if (jsonEncode(old.design.toJson()) == jsonEncode(design.toJson())) {
    return null;
  }
  final fontsChanged =
      jsonEncode(old.design.titleLanguages.toJson()) !=
          jsonEncode(design.titleLanguages.toJson()) ||
      jsonEncode(old.design.bodyLanguages.toJson()) !=
          jsonEncode(design.bodyLanguages.toJson()) ||
      jsonEncode(old.design.titleFont.toJson()) !=
          jsonEncode(design.titleFont.toJson()) ||
      jsonEncode(old.design.bodyFont.toJson()) !=
          jsonEncode(design.bodyFont.toJson());
  final replaced = <String>{};
  final scenes = old.scenes.map((scene) {
    if (!fontsChanged || !scene.elements.any((e) => e.isText)) return scene;
    replaced.add(scene.id);
    return StudioScene(
      title: scene.title,
      narration: scene.narration,
      visual: scene.visual,
      layout: scene.layout,
      links: scene.links,
      elements: scene.elements,
    );
  }).toList();
  final next = old.copyWith(
    design: design,
    clearProfile: true,
    scenes: scenes,
    approved: old.approved.difference(replaced),
  );
  // No inference is needed to change typography. Validate the embedded font
  // through the shared engine before saving or replacing approved draft IDs.
  if (fontsChanged) {
    for (final scene in next.scenes.where(next.ready)) {
      for (final graphic
          in next
              .buildScene(scene, size)
              .graphics
              .where((g) => g.text != null)) {
        await artworks.load(graphic);
      }
    }
  }
  return next;
}
