import '../../../core/document/domain/project.dart';
import '../../../core/document/domain/raster_artwork.dart';

const directorSvgCharacterLimit = 100000;
final _embeddedSvgContent = RegExp(
  r'<(?:[\w.-]+:)?(?:text|image)(?:\s|>)',
  caseSensitive: false,
);

/// Shared eligibility for context, batch preflight and standalone candidates.
/// Text and attached connectors retain their native edit path.
String? directorArtworkRevisionIssue(Graphic graphic) {
  if (graphic.locked || !graphic.visible) return 'protected_element';
  if (graphic.width <= 0 || graphic.height <= 0) {
    return 'invalid_target_geometry';
  }
  if (graphic.text != null || graphic.sourceJson['FlutterConnection'] is Map) {
    return 'use_native_element_edits';
  }
  final raster = rasterArtwork(graphic);
  if (raster != null) {
    if (raster.keys.any(
      (key) => !const ['bytes', 'png', 'crop'].contains(key),
    )) {
      return 'image_has_protected_reveal_regions';
    }
    return null;
  }
  if (graphic.svg == null) return 'missing_artwork';
  if (graphic.svg!.length > directorSvgCharacterLimit) {
    return 'artwork_exceeds_revision_context_limit';
  }
  if (_embeddedSvgContent.hasMatch(graphic.svg!)) {
    return 'embedded_text_or_image_requires_preserving_native_content';
  }
  return null;
}
