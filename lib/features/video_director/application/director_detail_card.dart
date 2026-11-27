import 'dart:math' as math;
import 'dart:ui';

import '../../../domain/project.dart';
import '../../../engine/artwork.dart';
import '../../../domain/graphic_connections.dart';
import '../../../engine/brand_signature.dart';
import '../../../engine/graphic_transform.dart';
import '../../../engine/text/text_direction.dart';
import '../../../engine/timeline.dart';
import '../../scene_sync/domain/sync_composition.dart';
import '../../scene_sync/domain/sync_document.dart';
import '../../scene_sync/domain/sync_scheduler.dart';
import '../../scene_sync/infrastructure/sync_clearance_builder.dart';
import '../domain/director_detail.dart';
import '../../script_studio/domain/studio_document.dart';

/// Borrows rendering, font shaping and ink coverage. Produces ordinary editable
/// text, frame and connector inside one uncommitted scene; the document owner retains history/save.
class DirectorDetailCard {
  const DirectorDetailCard(this.art);
  final ArtworkStore art;

  Future<({Scene scene, double reviewTime})> prepare({
    required Scene scene,
    required ProjectSettings settings,
    required SpeechTranscript transcript,
    required Map<String, dynamic> args,
    required bool Function() active,
  }) async {
    void check() {
      if (!active()) throw const FormatException('stale_project');
    }

    check();
    final quote = DirectorDetailQuote(transcript, args);
    final raw = scene.sourceJson[sceneSyncKey];
    if (scene.cameras.isNotEmpty ||
        scene.sourceJson.containsKey(directorDetailKey) ||
        raw is! Map) {
      throw const FormatException('Invalid automatic direction plan.');
    }
    final ids = args['ids'];
    if (ids is! List || ids.length != 1) {
      throw const FormatException('Unknown element');
    }
    final target = scene.graphics.where((g) => g.id == ids.single).firstOrNull;
    if (target == null || target.locked || !target.visible) {
      throw const FormatException('Protected element');
    }
    final region = args['region'];
    if (region is! List ||
        region.length != 4 ||
        region.any((v) => v is! num || !v.isFinite || v < 0 || v > 1) ||
        region[2] <= region[0] ||
        region[3] <= region[1]) {
      throw const FormatException('Invalid automatic direction plan.');
    }
    final local = Offset(
      target.x + target.width * (region[0] + region[2]) / 2,
      target.y + target.height * (region[1] + region[3]) / 2,
    );
    final related = rotatePoint(local, target.rect.center, target.rotation);
    final plan = await ScenePlan.build(scene, settings, art, isCurrent: active);
    check();
    final originalEnd = plan.graphics.fold<double>(
      0,
      (v, g) => math.max(v, g.start + g.duration),
    );
    final cues = <SyncCue>[];
    var cursor = 0.0;
    final group = newId();
    final textSize =
        settings.size.width *
        directorDetailTextPixels /
        directorDetailReviewWidth;
    final template =
        scene.graphics.where((g) => g.visible && g.text != null).firstOrNull ??
        Graphic();
    final rtl =
        paragraphDirection(quote.words.skip(1).map((w) => w.text).join(' ')) ==
        TextDirection.rtl;
    final headingRtl =
        paragraphDirection(quote.words.first.text) == TextDirection.rtl;
    final text = <Graphic>[];
    for (final entry in quote.words.indexed) {
      final id = newId(), word = entry.$2;
      final start = math.max(
        0.0,
        word.start - WhiteboardSyncPolicy.visualLeadSeconds,
      );
      final duration = WhiteboardSyncPolicy.minDrawingSeconds;
      if (start < cursor - syncTimeTolerance ||
          start + duration >
              word.end + WhiteboardSyncPolicy.maxLateStartSeconds) {
        throw const FormatException('Recording boundaries need review');
      }
      final cue = SyncCue(
        id: id,
        graphicId: id,
        start: start,
        duration: duration,
        firstWord: quote.indices[entry.$1],
        lastWord: quote.indices[entry.$1],
      );
      cues.add(cue);
      text.add(
        Graphic(
          id: id,
          name: word.text,
          text: entry.$1 == 0
              ? word.text
              : '$directorDetailItemPrefix${word.text}',
          groupId: group,
          font: template.font,
          fontData: template.fontData,
          languageFonts: template.languageFonts,
          fontSize: textSize,
          color: settings.strokeColor,
          bold: entry.$1 == 0,
          underline: entry.$1 == 0,
          sourceJson: freezeSource({
            directorDetailKey: {'word': quote.indices[entry.$1]},
          }),
        ),
      );
      cursor = cue.end;
    }
    final frameId = newId(), relationId = newId();
    for (final id in [frameId, relationId]) {
      final cue = SyncCue(
        id: id,
        graphicId: id,
        start: cursor,
        duration: WhiteboardSyncPolicy.minDrawingSeconds,
        firstWord: quote.indices.first,
        lastWord: quote.indices.last,
      );
      cues.add(cue);
      cursor = cue.end;
    }
    final firstStart = cues.first.start;
    if (cursor + directorDetailMinimumHold > plan.duration ||
        plan.graphics.any(
          (g) =>
              g.exit != null ||
              // Original content must be settled. Existing safe emphasis may
              // keep its own beat between terms, never during their strokes.
              ((g.graphic.sourceJson[graphicSyncKey] is! Map ||
                      g.graphic.sourceJson[graphicSyncKey]['generated'] !=
                          true) &&
                  g.start + g.duration > firstStart) ||
              cues.any(
                (c) => g.start < c.end && g.start + g.duration > c.start,
              ) ||
              (g.start < cursor + directorDetailMinimumHold &&
                  g.start + g.duration > cursor),
        ) ||
        plan.graphics.firstWhere((g) => g.graphic.id == target.id).start +
                plan.graphics
                    .firstWhere((g) => g.graphic.id == target.id)
                    .duration >
            firstStart) {
      throw const FormatException('Recording boundaries need review');
    }
    final sizes = <Size>[];
    for (final g in text) {
      sizes.add((await art.load(g)).size);
      check();
    }
    final gap = textSize * directorDetailGapEm,
        padding = textSize * directorDetailPaddingEm;
    final layouts = directorDetailLayouts(
      sizes,
      gap: gap,
      padding: padding,
      relationGap: textSize * directorDetailRelationGapEm,
      rtl: rtl,
      headingRtl: headingRtl,
    );
    final coverage = await buildSyncInkClearance(scene, art, settings, active);
    check();
    final brand = settings.showBrand
        ? BrandSignature.bounds(settings.size, settings.brandCorner)
        : null;
    final visible = scene.graphics
        .where((g) => g.visible)
        .toList(growable: false);
    Rect? bounds;
    List<Offset>? offsets;
    for (final layout in layouts) {
      bounds = placeDirectorDetail(
        canvas: settings.size,
        card: layout.size,
        relatedPoint: related,
        active: active,
        occupied: (p, radius) =>
            (brand?.inflate(radius).contains(p) ?? false) ||
            visible.any((g) => coverage.intersects(g, p, radius)),
      );
      if (bounds != null) {
        offsets = layout.positions;
        break;
      }
    }
    if (bounds == null || offsets == null) {
      throw const FormatException('An emphasis overlaps nearby artwork.');
    }
    final placed = [
      for (final entry in text.indexed)
        entry.$2.copyWith(
          x: bounds.left + offsets[entry.$1].dx,
          y: bounds.top + offsets[entry.$1].dy,
          width: sizes[entry.$1].width,
          height: sizes[entry.$1].height,
        ),
    ];
    final itemBounds = placed
        .skip(1)
        .map((g) => g.rect)
        .reduce((a, b) => a.expandToInclude(b));
    final frameBounds = itemBounds.inflate(
      textSize * directorDetailFramePaddingEm,
    );
    final stroke = settings.strokeWidth;
    if (!stroke.isFinite ||
        stroke <= 0 ||
        frameBounds.width <= stroke ||
        frameBounds.height <= stroke) {
      throw const FormatException('An emphasis overlaps nearby artwork.');
    }
    final color =
        '#${(settings.strokeColor & 0xffffff).toRadixString(16).padLeft(6, '0')}';
    placed.add(
      Graphic(
        id: frameId,
        name: quote.words.first.text,
        groupId: group,
        x: frameBounds.left,
        y: frameBounds.top,
        width: frameBounds.width,
        height: frameBounds.height,
        svg:
            '<svg xmlns="http://www.w3.org/2000/svg" width="${frameBounds.width}" height="${frameBounds.height}"><rect x="${stroke / 2}" y="${stroke / 2}" width="${frameBounds.width - stroke}" height="${frameBounds.height - stroke}" rx="${stroke * 2}" fill="none" stroke="$color" stroke-width="$stroke"/></svg>',
        sourceJson: freezeSource({
          directorDetailKey: {'role': 'frame'},
        }),
      ),
    );
    placed.add(
      Graphic(
        id: relationId,
        name: quote.words.first.text,
        groupId: group,
        sourceJson: freezeSource({
          directorDetailKey: {'role': 'relation'},
          'FlutterConnection': {
            'from': placed.first.id,
            'to': frameId,
            'arrow': true,
            'stroke': color,
          },
        }),
      ),
    );
    final connected = resolveGraphicConnections(placed);
    if (connected.length != placed.length ||
        connected.any(
          (g) =>
              !bounds!.contains(g.rect.topLeft) ||
              !bounds.contains(g.rect.bottomRight),
        )) {
      throw const FormatException('An emphasis overlaps nearby artwork.');
    }
    placed.replaceRange(0, placed.length, connected);
    final oldCues = (raw['cues'] as List)
        .map((v) => SyncCue.fromJson(object(v)))
        .toList();
    final mergedCues = [...oldCues, ...cues]
      ..sort((a, b) => a.start.compareTo(b.start));
    // Do not split an existing group to insert a supplemental teaching beat.
    final originalGroups = <String, List<int>>{};
    for (final entry in mergedCues.indexed) {
      final group = scene.graphics
          .where((g) => g.id == entry.$2.id)
          .firstOrNull
          ?.groupId;
      if (group != null) (originalGroups[group] ??= []).add(entry.$1);
    }
    if (originalGroups.values.any(
      (positions) => positions.last - positions.first + 1 != positions.length,
    )) {
      throw const FormatException('Protected element');
    }
    final addedLinks = [
      for (final c in cues)
        ElementSpeechLink(
          graphicId: c.id,
          firstWord: c.firstWord,
          lastWord: c.lastWord,
          confidence: transcript.words[c.firstWord].confidence,
          reason: transcript.words[c.firstWord].text,
          dependencies: c.id == frameId
              ? text.map((g) => g.id).toList()
              : c.id == relationId
              ? [text.first.id, frameId]
              : const [],
        ),
    ];
    final candidate = composeSyncedScene(
      source: scene.copyWith(graphics: [...scene.graphics, ...placed]),
      schedule: SyncSchedule(mergedCues, const []),
      transcript: transcript,
      script: raw['script'] as String,
      language: raw['language'] as String? ?? 'auto',
      semanticIdentity: raw['semanticIdentity'] as String?,
      minEntranceSeconds: settings.entrance == Entrance.handDrawn ? 0 : .1,
      emphasisGraphics: {for (final g in scene.graphics) g.id: g},
      links: addedLinks,
    ).copyWith(holdDuration: plan.duration - math.max(originalEnd, cursor));
    final byId = {for (final g in candidate.graphics) g.id: g};
    if (scene.graphics.any(
      (g) =>
          byId[g.id] == null ||
          !sameSyncData(
            g.copyWith(delay: byId[g.id]!.delay).toJson(),
            byId[g.id]!.toJson(),
          ),
    )) {
      throw const FormatException('Invalid automatic direction plan.');
    }
    final compiled = await ScenePlan.build(
      candidate,
      settings,
      art,
      isCurrent: active,
    );
    final afterPlans = {for (final g in compiled.graphics) g.graphic.id: g};
    if ((compiled.duration - plan.duration).abs() > syncTimeTolerance ||
        plan.graphics.any(
          (g) =>
              (g.start - afterPlans[g.graphic.id]!.start).abs() >
              syncTimeTolerance,
        )) {
      throw const FormatException('Recording boundaries need review');
    }
    check();
    return (
      scene: candidate.copyWith(
        sourceJson: freezeSource({
          ...candidate.sourceJson,
          sceneSyncKey: {
            ...Map<String, dynamic>.from(raw),
            ...object(candidate.sourceJson[sceneSyncKey]),
            'links': [
              ...(raw['links'] as List? ?? []),
              ...addedLinks.map((l) => l.toJson()),
            ],
          },
          directorDetailKey: {
            'version': 1,
            'headingWord': quote.indices.first,
            'itemWords': quote.indices.skip(1).toList(),
            'graphicIds': placed.map((g) => g.id).toList(),
            'targetId': target.id,
            'region': region,
            'fontPixelsAt480': directorDetailTextPixels,
            'bounds': [bounds.left, bounds.top, bounds.width, bounds.height],
          },
        }),
      ),
      reviewTime: cursor + directorDetailMinimumHold / 2,
    );
  }
}
