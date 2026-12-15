import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/code_text.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/scene_sync/domain/sync_composition.dart';
import 'package:mbsketch/features/scene_sync/domain/sync_document.dart';
import 'package:mbsketch/features/scene_sync/domain/sync_scheduler.dart';
import 'package:mbsketch/features/scene_sync/data/scene_linker.dart';
import 'package:mbsketch/features/technical_studio/domain/composition/technical_board_composer.dart';
import 'package:mbsketch/features/technical_studio/domain/technical_board.dart';
import 'package:mbsketch/features/technical_studio/domain/technical_board_geometry.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final kind in ['file_reference', 'code', 'code_ar', 'error']) {
    test(
      '$kind reveals each source highlight with its explanatory phrase',
      () async {
        final input = jsonDecode(
          await File('test/fixtures/technical_boards/$kind.json')
              .readAsString(),
        ) as Map<String, dynamic>;
        if (kind == 'code_ar') {
          input['annotations'] = [
            {'quote': 'void main()', 'label': 'بداية الدالة'},
            {'quote': 'print', 'label': 'استدعاء الطباعة'},
          ];
        }
        final art = ArtworkStore();
        addTearDown(art.dispose);
        final scene = await TechnicalBoardComposer(art).compose(
          TechnicalBoard.fromJson(input),
          const Size(960, 540),
          active: () => true,
        );
        final marks = scene.graphics
            .where(
              (g) => g.name == 'Source emphasis' || g.name == 'تمييز الكود',
            )
            .toList();
        expect(marks, hasLength(2));
        final groups = marks.map((g) => g.groupId!).toSet().toList();
        expect(groups, hasLength(kind == 'error' ? 1 : 2));
        for (final mark in marks) {
          expect(mark.duration, greaterThan(0));
          expect(mark.svg, contains('fill-opacity="0.12"'));
          final members = scene.graphics.where(
            (g) => g.groupId == mark.groupId,
          );
          expect(
            members.any(
              (g) => g.text != null && !hasCodeTextLayout(g.sourceJson),
            ),
            true,
            reason:
                'A highlight shares the note phrase, never the source group.',
          );
          expect(members.any((g) => hasCodeTextLayout(g.sourceJson)), false);
        }
        final transcript = SpeechTranscript(
          engine: 'contract-fixture',
          fingerprint: kind,
          words: [
            const SpeechWord('source', 0, 6, 1),
            for (var i = 0; i < groups.length; i++)
              SpeechWord('explanation $i', 8.0 + i * 8, 14.0 + i * 8, 1),
          ],
        );
        final links = [
          for (final g in scene.graphics)
            ElementSpeechLink(
              graphicId: g.id,
              firstWord: g.groupId == null ? 0 : groups.indexOf(g.groupId!) + 1,
              lastWord: g.groupId == null ? 0 : groups.indexOf(g.groupId!) + 1,
              confidence: 1,
              reason: 'Explicit fixture phrase',
              emphasis: SyncEmphasis.none,
            ),
        ];
        final schedule = const WhiteboardSyncPolicy().schedule(
          scene: scene,
          transcript: transcript,
          links: links,
          drawingCosts: {for (final g in scene.graphics) g.id: g.duration},
          semanticOrder: true,
        );
        expect(
          schedule.valid,
          true,
          reason: '${schedule.issues.map((i) => i.message)}',
        );
        final cues = {for (final cue in schedule.cues) cue.graphicId: cue};
        final sourceEnd = scene.graphics
            .where((g) => hasCodeTextLayout(g.sourceJson))
            .map((g) => cues[g.id]!.end)
            .reduce((a, b) => a > b ? a : b);
        for (final mark in marks) {
          final cue = cues[mark.id]!;
          expect(cue.start, greaterThan(sourceEnd));
          final phrase = transcript.words[groups.indexOf(mark.groupId!) + 1];
          // The explanation endpoint now precedes its highlight/connector in
          // the same group. Verify the actual phrase window, not an artificial
          // requirement that every group member begin simultaneously.
          expect(
            cue.start,
            greaterThanOrEqualTo(
              phrase.start - WhiteboardSyncPolicy.visualLeadSeconds - .001,
            ),
          );
          expect(cue.end, lessThanOrEqualTo(phrase.end + .001));
        }
        if (groups.length == 2) {
          expect(
            cues[marks.last.id]!.start - cues[marks.first.id]!.start,
            greaterThan(7),
          );
        }
        final synced = composeSyncedScene(
          source: scene,
          schedule: schedule,
          transcript: transcript,
          script: '',
          emphasisGraphics: const {},
          links: links,
        );
        expect(validSyncCommit(scene, synced), true);
        expect(
          synced.graphics.map((g) => g.id).toSet(),
          scene.graphics.map((g) => g.id).toSet(),
        );
        for (final g in scene.graphics.where((g) => g.text != null)) {
          expect(synced.graphics.singleWhere((s) => s.id == g.id).text, g.text);
        }
      },
    );
  }
  for (final kind in ['file', 'code', 'error', 'device']) {
    test(
      '$kind composes explanation endpoints before their connectors',
      () async {
        final input = jsonDecode(
          await File('test/fixtures/technical_boards/$kind.json')
              .readAsString(),
        ) as Map<String, dynamic>;
        final art = ArtworkStore();
        addTearDown(art.dispose);
        final scene = await TechnicalBoardComposer(art).compose(
          TechnicalBoard.fromJson(input),
          const Size(960, 540),
          active: () => true,
        );
        final arrows = scene.graphics
            .where(
              (g) => g.svg?.contains('<polyline') == true && g.groupId != null,
            )
            .toList();
        expect(arrows, isNotEmpty);
        for (final arrow in arrows) {
          final labels = scene.graphics.where(
            (g) =>
                g.groupId == arrow.groupId &&
                g.text != null &&
                !hasCodeTextLayout(g.sourceJson),
          );
          expect(labels, isNotEmpty);
          for (final label in labels) {
            expect(
              scene.graphics.indexOf(label),
              lessThan(scene.graphics.indexOf(arrow)),
            );
          }
        }
      },
    );
  }
  test('captured distinct phrase windows remain schedulable with real artwork costs', () async {
    final fixture = jsonDecode(
      await File('test/fixtures/technical_boards/endpoint_phrase_order.json')
          .readAsString(),
    ) as Map<String, dynamic>;
    final art = ArtworkStore();
    addTearDown(art.dispose);
    final composed = await TechnicalBoardComposer(art).compose(
      TechnicalBoard.fromJson(fixture['visual']),
      const Size(960, 540),
      active: () => true,
    );
    String key(String name, String? text, List<num> bounds) => jsonEncode([
      name,
      text,
      bounds.map((n) => n.toStringAsFixed(5)).toList(),
    ]);
    final remaining = <String, List<Map>>{};
    for (final e in (fixture['elements'] as List).cast<Map>()) {
      remaining
          .putIfAbsent(
            key(e['name'], e['text'], (e['bounds'] as List).cast<num>()),
            () => [],
          )
          .add(e);
    }
    final graphics = <Graphic>[];
    for (final g in composed.graphics) {
      List<Map>? candidates;
      if (g.name == fixture['visual']['title'] &&
          g.text == fixture['visual']['title']) {
        // Retain the historical phrase fixture. Only the intentionally safer
        // title band changed; every other element still matches exact geometry.
        final titles = remaining.values
            .expand((rows) => rows)
            .where((row) => row['name'] == g.name && row['text'] == g.text)
            .toList();
        expect(titles, hasLength(1));
        final title = titles.single;
        candidates =
            remaining[key(
              title['name'],
              title['text'],
              (title['bounds'] as List).cast<num>(),
            )];
        expect(g.rect.top, TechnicalPageLayout.title.top);
        expect(
          g.rect.bottom,
          lessThanOrEqualTo(TechnicalPageLayout.title.bottom),
        );
        expect(
          g.rect.left,
          greaterThanOrEqualTo(TechnicalPageLayout.title.left),
        );
        expect(
          g.rect.right,
          lessThanOrEqualTo(TechnicalPageLayout.title.right),
        );
        final artwork = await art.load(g);
        expect(
          g.fontSize * g.height / artwork.size.height,
          greaterThanOrEqualTo(technicalMinimumLabelSourceSize),
        );
      } else {
        candidates =
            remaining[key(g.name, g.text, [g.x, g.y, g.width, g.height])];
      }
      expect(candidates, isNotEmpty);
      final e = candidates!.removeAt(0);
      graphics.add(
        g.copyWith(
          id: e['graphicId'],
          groupId: e['groupId'],
          duration: g.duration == 0 ? 0 : .45,
          delay: 0,
        ),
      );
    }
    expect(remaining.values.every((v) => v.isEmpty), true);
    final scene = composed.copyWith(graphics: graphics);
    final transcript = SpeechTranscript.fromJson({
      'words': fixture['words'],
      'engine': 'captured-window-fixture',
      'fingerprint': 'endpoint-order',
    });
    final links = parseSceneLinks(
      fixture['response'],
      graphics.map((g) => g.id).toSet(),
      transcript.words.length,
    );
    final costs = <String, double>{};
    for (final g in graphics) {
      final artwork = await art.load(g);
      final scale = math.min(
        g.width / artwork.size.width,
        g.height / artwork.size.height,
      );
      costs[g.id] =
          math.sqrt(math.max(0, artwork.length * scale)) / 9 +
          math.sqrt(artwork.metrics.length) / 8;
    }
    final schedule = const WhiteboardSyncPolicy().schedule(
      scene: scene,
      transcript: transcript,
      links: links,
      drawingCosts: costs,
      semanticOrder: true,
    );
    // The saved response lists the former highlight/arrow/label sequence.
    // Preserve that as the failing counterexample; no link/timing repair is
    // needed when the composer makes each annotation endpoint available first.
    final byId = {for (final g in graphics) g.id: g};
    final priorOrder = const WhiteboardSyncPolicy().schedule(
      scene: scene.copyWith(
        graphics: [
          for (final e in (fixture['elements'] as List).cast<Map>())
            byId[e['graphicId']]!,
        ],
      ),
      transcript: transcript,
      links: links,
      drawingCosts: costs,
      semanticOrder: true,
    );
    expect(priorOrder.valid, false);
    expect(
      schedule.valid,
      true,
      reason: '${schedule.issues.map((i) => i.message)}',
    );
    final cues = {for (final c in schedule.cues) c.graphicId: c};
    final marks = graphics.where((g) => g.name == 'تمييز الكود').toList();
    expect(marks, hasLength(2));
    for (final mark in marks) {
      final link = links.singleWhere((l) => l.graphicId == mark.id);
      final cue = cues[mark.id]!;
      expect(cue.duration, greaterThan(0));
      expect(
        cue.end,
        lessThanOrEqualTo(transcript.words[link.lastWord].end + .001),
      );
      for (final dependency in syncRevealDependencies(mark, link)) {
        expect(cue.start, greaterThanOrEqualTo(cues[dependency]!.end - .001));
      }
    }
  });
}
