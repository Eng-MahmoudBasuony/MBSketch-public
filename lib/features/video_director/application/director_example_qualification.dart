import 'dart:ui';

import '../../../domain/project.dart';
import '../../../engine/artwork.dart';
import '../../../engine/brand_signature.dart';
import '../../../engine/text/text_direction.dart';
import '../../../engine/timeline.dart';
import '../../scene_sync/domain/sync_document.dart';
import '../../scene_sync/infrastructure/sync_clearance_builder.dart';
import '../domain/director_detail.dart';
import '../domain/director_example_qualification.dart';
import 'director_illustration_review.dart';

const directorExampleQualificationTextPixels = 12.0;
const directorExampleQualificationReviewWidth = 480.0;

// Document content follows its spoken language, independently of the UI locale.
const directorFileStructureExampleEnglish = 'Illustrative\nfile structure';
const directorFileStructureExampleArabic = 'مثال توضيحي\nلبنية الملفات';

/// Adds ordinary editable opening-context text to an uncommitted composition.
/// Borrows fonts/rendering/ink clearance; owns no cache, history or resources.
class DirectorExampleQualification {
  const DirectorExampleQualification(this.art);
  final ArtworkStore art;

  Future<Scene> compose({
    required Scene scene,
    required ProjectSettings settings,
    required Set<String> targets,
    required String narration,
    required bool Function() active,
  }) async {
    void check() {
      if (!active()) throw const FormatException('stale_project');
    }

    check();
    final selected = scene.graphics
        .where((g) => targets.contains(g.id))
        .toList();
    if (targets.isEmpty ||
        selected.length != targets.length ||
        selected.any((g) => !g.visible || g.locked) ||
        scene.graphics.any(isDirectorExampleQualification)) {
      throw const FormatException(directorIllustrationReviewRejected);
    }
    final template =
        scene.graphics.where((g) => g.visible && g.text != null).firstOrNull ??
        Graphic();
    final value = paragraphDirection(narration) == TextDirection.rtl
        ? directorFileStructureExampleArabic
        : directorFileStructureExampleEnglish;
    var caption = Graphic(
      text: value,
      name: value,
      font: template.font,
      fontData: template.fontData,
      languageFonts: template.languageFonts,
      bold: true,
      fontSize:
          settings.size.width *
          directorExampleQualificationTextPixels /
          directorExampleQualificationReviewWidth,
      color: settings.strokeColor,
      duration: 0,
      delay: 0,
      sourceJson: {
        directorExampleQualificationKey: {
          'kind': directorExampleQualificationKind,
          'targets': targets.toList(),
        },
      },
    );
    final measured = await art.load(caption);
    check();
    if (measured.warnings.isNotEmpty ||
        measured.size.isEmpty ||
        !measured.size.width.isFinite ||
        !measured.size.height.isFinite) {
      throw const FormatException(directorIllustrationReviewRejected);
    }
    final coverage = await buildSyncInkClearance(scene, art, settings, active);
    check();
    final brand = settings.showBrand
        ? BrandSignature.bounds(settings.size, settings.brandCorner)
        : null;
    final related = selected
        .map((g) => g.rect)
        .reduce((a, b) => a.expandToInclude(b));
    final bounds = placeDirectorDetail(
      canvas: settings.size,
      card: measured.size,
      relatedPoint: related.center,
      active: active,
      occupied: (p, radius) =>
          (brand?.inflate(radius).contains(p) ?? false) ||
          scene.graphics
              .where((g) => g.visible)
              .any(
                (g) =>
                    g.rect.inflate(radius).contains(p) ||
                    coverage.intersects(g, p, radius),
              ),
    );
    check();
    if (bounds == null) {
      throw const FormatException(directorIllustrationReviewRejected);
    }
    caption = caption.copyWith(
      x: bounds.left,
      y: bounds.top,
      width: measured.size.width,
      height: measured.size.height,
    );
    final candidate = scene.copyWith(graphics: [caption, ...scene.graphics]);
    validateDirectorExampleQualifications(candidate);
    return candidate;
  }
}

/// The shared plan is the authority for cumulative start times and entrance
/// duration. Zero fields alone do not prove opening visibility after reordering.
Future<void> verifyDirectorExampleQualificationTiming({
  required Scene scene,
  required ProjectSettings settings,
  required ArtworkStore art,
  required bool Function() active,
}) async {
  validateDirectorExampleQualifications(scene);
  if (!scene.graphics.any(isDirectorExampleQualification)) return;
  final plan = await ScenePlan.build(scene, settings, art, isCurrent: active);
  if (!active()) throw const FormatException('stale_project');
  final byId = {for (final g in plan.graphics) g.graphic.id: g};
  for (final graphic in scene.graphics.where(isDirectorExampleQualification)) {
    final caption = byId[graphic.id]!;
    final targets =
        graphic.sourceJson[directorExampleQualificationKey]['targets'] as List;
    if (caption.start.abs() > syncTimeTolerance ||
        caption.exit != null ||
        targets.any(
          (id) =>
              !byId.containsKey(id) ||
              caption.start + caption.duration >
                  byId[id]!.start + syncTimeTolerance,
        )) {
      throw const FormatException(directorIllustrationReviewRejected);
    }
  }
}
