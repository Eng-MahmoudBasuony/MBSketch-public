import 'dart:async';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/features/scene_sync/domain/sync_composition.dart';
import 'package:mbsketch/features/scene_sync/domain/sync_document.dart';
import 'package:mbsketch/core/generation/contracts/studio_ai.dart';
import 'package:mbsketch/features/video_director/domain/reviews/director_attention_review.dart';
import 'package:mbsketch/features/video_director/domain/production/director_detail_card.dart';
import 'package:mbsketch/features/video_director/domain/director_detail.dart';

import 'script_studio_test.dart' show FakeStudioAi;

class DetailAi extends FakeStudioAi implements VisualStudioAi {
  bool approved = true;
  int calls = 0;
  Completer<void>? approvalGate;
  @override
  Future<Map<String, dynamic>> generateVisual({
    required String instructions,
    required String prompt,
    required Map<String, dynamic> schema,
    required String model,
    required Uint8List image,
  }) async {
    calls++;
    if ((schema['properties'] as Map).containsKey('approved')) {
      await approvalGate?.future;
      return {
        'approved': approved,
        'reason': 'The spoken relationship is readable with the board intact.',
      };
    }
    return {
      ...detailArgs(),
      'decision': 'detailCard',
      'reason': 'Enlarge only the small essential spoken relationship.',
      'contextRegions': [
        [0, 0, 1, 1],
      ],
    };
  }
}

Map<String, dynamic> detailArgs() => {
  'ids': ['board'],
  'region': [0, 0, 1, 1],
  'firstWord': 0,
  'lastWord': 3,
  'detailWords': [1, 2, 3],
};

SpeechTranscript speech([
  List<String> text = const ['ref', 'Commit', 'Branch', 'Tag'],
]) => SpeechTranscript(
  engine: 'verified fixture',
  fingerprint: 'source',
  words: [
    for (var i = 0; i < text.length; i++)
      SpeechWord(text[i], 3.0 + i, 3.7 + i, 1),
  ],
);

Scene fixture(SpeechTranscript transcript, {String? svg}) {
  final source = Scene(
    id: 'scene',
    name: 'Approved',
    holdDuration: 9,
    graphics: [
      Graphic(
        id: 'board',
        x: 20,
        y: 20,
        width: 200,
        height: 150,
        svg: svg ?? '<svg width="200" height="150"><rect width="200" height="150" fill="white" stroke="black"/></svg>',
      ),
    ],
  );
  return composeSyncedScene(
    source: source,
    schedule: SyncSchedule([
      const SyncCue(
        id: 'board',
        graphicId: 'board',
        start: 0,
        duration: 1,
        firstWord: 0,
        lastWord: 0,
      ),
    ], const []),
    transcript: transcript,
    script: transcript.words.map((w) => w.text).join(' '),
    emphasisGraphics: const {},
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ArtworkStore art;
  setUp(() => art = ArtworkStore());
  tearDown(() => art.dispose());
  test('native detail quotes timed source words, preserves originals and duration, ignoring legacy watermark placement', () async {
    final words = speech(), source = fixture(speech());
    final encoded = source.toJson();
    final settings = ProjectSettings(showBrand: true);
    final next = await DirectorDetailCard(art).prepare(
      scene: source,
      settings: settings,
      transcript: words,
      args: detailArgs(),
      active: () => true,
    );
    final added = next.scene.graphics.skip(source.graphics.length).toList();
    final terms = added.where((g) => g.text != null).toList();
    expect(
      terms.map(
        (g) => g.text!.replaceFirst(directorDetailItemPrefix, '').trim(),
      ),
      words.words.map((w) => w.text),
    );
    expect(next.scene.graphics.first.toJson(), source.graphics.first.toJson());
    expect(added.map((g) => g.groupId).toSet(), hasLength(1));
    final frame = added.singleWhere(
      (g) => g.sourceJson[directorDetailKey]['role'] == 'frame',
    );
    final relation = added.singleWhere(
      (g) => g.sourceJson['FlutterConnection'] is Map,
    );
    expect(relation.sourceJson['FlutterConnection']['from'], terms.first.id);
    expect(relation.sourceJson['FlutterConnection']['to'], frame.id);
    expect(relation.svg, isNotEmpty);
    expect(
      terms
          .skip(1)
          .every(
            (g) =>
                frame.rect.contains(g.rect.topLeft) &&
                frame.rect.contains(g.rect.bottomRight),
          ),
      true,
    );

    expect(terms.every((g) => g.fontSize == 32), true);
    expect(next.scene.cameras, isEmpty);
    expect(next.scene.audioClips, source.audioClips);
    final plan = await ScenePlan.build(next.scene, settings, art);
    expect(plan.duration, closeTo(10, 1e-9));
    for (final entry
        in plan.graphics.where((g) => g.graphic.text != null).indexed) {
      expect(entry.$2.start, closeTo(words.words[entry.$1].start - .25, 1e-9));
      expect(entry.$2.graphic.rect.overlaps(source.graphics.first.rect), false);
    }
    final unbranded = await DirectorDetailCard(art).prepare(
      scene: source,
      settings: settings.copyWith(showBrand: false),
      transcript: words,
      args: detailArgs(),
      active: () => true,
    );
    expect(
      unbranded.scene.graphics.map((g) => g.rect),
      next.scene.graphics.map((g) => g.rect),
    );
    final project = DoodleProject(scenes: [next.scene]);
    expect(DoodleProject.decode(project.encode()).encode(), project.encode());
    expect(source.toJson(), encoded);
  });
  test('pinned emphasis can keep a separate beat between terms or after quiet reading; overlaps are rejected', () async {
    final words = speech(), source = fixture(words);
    for (final start in [3.25, 9.5, 3.0]) {
      final late = Graphic(
        id: 'late',
        text: 'develop',
        x: 700,
        y: 30,
        width: 120,
        height: 30,
      );
      final original = composeSyncedScene(
        source: source,
        schedule: SyncSchedule([
          SyncCue.fromJson(
            Map<String, dynamic>.from(
              (source.sourceJson[sceneSyncKey]['cues'] as List).single,
            ),
          ),
          SyncCue(
            id: 'late',
            graphicId: 'board',
            start: start,
            duration: .3,
            firstWord: 3,
            lastWord: 3,
            pinStart: true,
            pinDuration: true,
            emphasis: SyncEmphasis.underline,
          ),
        ], const []),
        transcript: words,
        script: 'ref Commit Branch Tag',
        emphasisGraphics: {'late': late},
      ).copyWith(holdDuration: 10 - start - .3);
      final future = DirectorDetailCard(art).prepare(
        scene: original,
        settings: ProjectSettings(),
        transcript: words,
        args: detailArgs(),
        active: () => true,
      );
      if (start == 3.0) {
        await expectLater(future, throwsFormatException);
        continue;
      }
      final changed = await future;
      final after = await ScenePlan.build(
        changed.scene,
        ProjectSettings(),
        art,
      );
      expect(after.duration, closeTo(10, 1e-9));
      expect(
        after.graphics.firstWhere((g) => g.graphic.id == 'late').start,
        start,
      );
      final kept = changed.scene.graphics.firstWhere((g) => g.id == 'late');
      expect(
        kept.copyWith(delay: original.graphics.last.delay).toJson(),
        original.graphics.last.toJson(),
      );
      expect(kept.sourceJson[graphicSyncKey]['cue']['pinStart'], true);
    }
  });
  test('an intentional full-canvas white fill is protected rather than treated as empty paper', () async {
    final words = speech();
    final original = fixture(
      words,
      svg: '<svg width="960" height="540"><rect width="960" height="540" fill="white"/></svg>',
    );
    final source = original.copyWith(
      graphics: [
        original.graphics.single.copyWith(x: 0, y: 0, width: 960, height: 540),
      ],
    );
    await expectLater(
      DirectorDetailCard(art).prepare(
        scene: source,
        settings: ProjectSettings(),
        transcript: words,
        args: detailArgs(),
        active: () => true,
      ),
      throwsFormatException,
    );
  });
  test(
    'Arabic items keep source reveal order and use right-to-left positions',
    () async {
      final words = speech(['المرجع', 'التزام', 'فرع', 'وسم']);
      final next = await DirectorDetailCard(art).prepare(
        scene: fixture(words),
        settings: ProjectSettings(),
        transcript: words,
        args: detailArgs(),
        active: () => true,
      );
      final items = next.scene.graphics
          .skip(2)
          .where((g) => g.text != null)
          .toList();
      expect(items.map((g) => g.text), ['• التزام', '• فرع', '• وسم']);
      expect(
        items.map((g) => (g.rect.right * 1000).round()).toSet(),
        hasLength(1),
      );
      expect(items[0].y, lessThan(items[1].y));
      expect(items[1].y, lessThan(items[2].y));
      expect(next.scene.graphics[1].text, 'المرجع');
    },
  );
  test('reported inverted bottom coordinate is rejected without converting width/height or changing artwork', () async {
    final words = speech(), source = fixture(speech());
    final before = source.toJson();
    for (final region in [
      [.09, .55, .89, .43],
      [0.0, 0.0, double.nan, 1.0],
    ]) {
      await expectLater(
        DirectorDetailCard(art).prepare(
          scene: source,
          settings: ProjectSettings(),
          transcript: words,
          args: {...detailArgs(), 'region': region},
          active: () => true,
        ),
        throwsFormatException,
      );
      expect(source.toJson(), before);
    }
  });
  test('source index validation rejects guessed, duplicated, low-confidence or reordered terms', () {
    for (final patch in [
      {'firstWord': -1},
      {'lastWord': 10},
      {
        'detailWords': [1, 1, 3],
      },
      {
        'detailWords': [3, 2],
      },
      {'detailWords': []},
      {
        'detailWords': ['invented'],
      },
    ]) {
      expect(
        () => DirectorDetailQuote(speech(), {...detailArgs(), ...patch}),
        throwsFormatException,
      );
    }
    final low = SpeechTranscript(
      engine: 'fixture',
      fingerprint: 'low',
      words: [const SpeechWord('ref', 3, 3.7, .2), ...speech().words.skip(1)],
    );
    expect(() => DirectorDetailQuote(low, detailArgs()), throwsFormatException);
  });
  test('compact relationships give each item a distinct row and retain native glyph sizes in narrow paper', () {
    const sizes = [Size(30, 24), Size(100, 24), Size(90, 24), Size(60, 28)];
    const empty = Rect.fromLTWH(640, 384, 224, 144);
    final layouts = directorDetailLayouts(
      sizes,
      gap: 14,
      padding: 12,
      relationGap: 24,
      rtl: false,
      headingRtl: false,
    );
    bool occupied(Offset p, double radius) =>
        !empty.contains(p - Offset(radius, radius)) ||
        !empty.contains(p + Offset(radius, radius));
    expect(
      placeDirectorDetail(
        canvas: const Size(960, 540),
        card: layouts.last.size,
        relatedPoint: empty.center,
        occupied: occupied,
        active: () => true,
      ),
      isNull,
    );
    final choices = [
      for (final l in layouts)
        (
          l,
          placeDirectorDetail(
            canvas: const Size(960, 540),
            card: l.size,
            relatedPoint: empty.center,
            occupied: occupied,
            active: () => true,
          ),
        ),
    ];
    final chosen = choices.firstWhere((c) => c.$2 != null).$1;
    expect(chosen.rows, 3);
    for (var i = 0; i < sizes.length; i++) {
      final rect = chosen.positions[i] & sizes[i];
      expect(rect.right, lessThanOrEqualTo(chosen.size.width));
      expect(rect.bottom, lessThanOrEqualTo(chosen.size.height));
      for (var j = i + 1; j < sizes.length; j++) {
        expect(rect.overlaps(chosen.positions[j] & sizes[j]), false);
      }
    }
    expect(
      directorDetailLayouts(
        [],
        gap: 14,
        padding: 12,
        relationGap: 24,
        rtl: false,
        headingRtl: false,
      ),
      isEmpty,
    );
  });
  test('clearance rejects occupied, oversized and cancelled placement without shrinking text', () {
    final canvas = const Size(960, 540), card = const Size(320, 80);
    expect(
      placeDirectorDetail(
        canvas: canvas,
        card: card,
        relatedPoint: Offset.zero,
        occupied: (_, _) => true,
        active: () => true,
      ),
      isNull,
    );
    expect(
      placeDirectorDetail(
        canvas: canvas,
        card: const Size(960, 540),
        relatedPoint: Offset.zero,
        occupied: (_, _) => false,
        active: () => true,
      ),
      isNull,
    );
    expect(
      () => placeDirectorDetail(
        canvas: canvas,
        card: card,
        relatedPoint: Offset.zero,
        occupied: (_, _) => false,
        active: () => false,
      ),
      throwsFormatException,
    );
  });
  test('early/short speech, manual cameras, protected targets and existing cards are left untouched', () async {
    final words = speech(), source = fixture(speech());
    for (final changed in [
      source.copyWith(cameras: [CameraMove()]),
      source.copyWith(
        graphics: [source.graphics.single.copyWith(locked: true)],
      ),
      source.copyWith(
        sourceJson: {...source.sourceJson, directorDetailKey: {}},
      ),
      source.copyWith(holdDuration: 0),
    ]) {
      final before = changed.toJson();
      await expectLater(
        DirectorDetailCard(art).prepare(
          scene: changed,
          settings: ProjectSettings(),
          transcript: words,
          args: detailArgs(),
          active: () => true,
        ),
        throwsFormatException,
      );
      expect(changed.toJson(), before);
    }
  });
  test('automatic review approves the actual 480px frame; rejection retains the original board', () async {
    final ai = DetailAi(), words = speech(), scene = fixture(speech());
    for (final approved in [true, false]) {
      ai.approved = approved;
      final next = await DirectorAttentionReview(ai, art).review(
        source: DoodleProject(scenes: [scene]),
        scene: scene,
        transcript: words,
        model: 'fixture',
        intact: true,
        returning: false,
        active: () => true,
      );
      expect(next.scene.graphics.length, approved ? 7 : 1);
      expect(next.scene.cameras, isEmpty);
      expect(
        next.scene.sourceJson[directorAttentionKey]['decision'],
        approved ? 'detailCard' : 'static',
      );
    }
    expect(ai.calls, 4);
  });
  test('cancellation during rendered approval rejects the whole uncommitted result', () async {
    final ai = DetailAi()..approvalGate = Completer<void>();
    final scene = fixture(speech());
    var active = true;
    final result = DirectorAttentionReview(ai, art).review(
      source: DoodleProject(scenes: [scene]),
      scene: scene,
      transcript: speech(),
      model: 'fixture',
      intact: true,
      returning: false,
      active: () => active,
    );
    while (ai.calls < 2) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    active = false;
    ai.approvalGate!.complete();
    await expectLater(result, throwsFormatException);
    expect(scene.graphics, hasLength(1));
  });
}
