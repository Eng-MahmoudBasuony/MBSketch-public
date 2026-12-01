import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/document/domain/output_variant.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/features/output_variants/domain/output_composition.dart';
import 'package:mbsketch/features/output_variants/presentation/output_editor/output_draft_cubit.dart';
import 'package:mbsketch/core/generation/contracts/studio_ai.dart';
import 'package:mbsketch/features/editor/application/editor_cubit.dart';
import 'package:mbsketch/features/output_variants/application/use_cases/output_version_operation.dart';

DoodleProject fixture() => DoodleProject(
  settings: const ProjectSettings(showBrand: false),
  scenes: [
    Scene(
      graphics: [
        Graphic(
          id: 'a',
          x: 10,
          y: 10,
          width: 150,
          height: 100,
          text: 'English',
          duration: 1,
          groupId: 'g',
        ),
        Graphic(
          id: 'b',
          x: 180,
          y: 30,
          width: 120,
          height: 100,
          text: 'العربية',
          delay: 2,
          duration: 1,
          groupId: 'g',
        ),
        Graphic(
          id: 'hidden',
          x: 700,
          y: 100,
          width: 120,
          height: 100,
          text: 'hidden',
          visible: false,
        ),
      ],
    ),
  ],
);
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('independent outputs share assets and preserve source order, timing and persisted variants', () {
    final source = fixture(),
        before = jsonEncode(
          fixture().scenes.first.graphics.map((g) => g.toJson()).toList(),
        );
    final portrait = fitOutput(source, 1080, 1920),
        square = fitOutput(source, 1080, 1080);
    final saved = source.copyWith(outputVariants: [portrait, square]);
    final reopened = DoodleProject.decode(saved.encode());
    expect(reopened.outputVariants.length, 2);
    expect(outputRevision(reopened), outputRevision(source));
    final composed = composeOutput(reopened, reopened.outputVariants.first);
    expect(
      composed.scenes.first.graphics.map((g) => g.id),
      source.scenes.first.graphics.map((g) => g.id),
    );
    for (var i = 0; i < source.scenes.first.graphics.length; i++) {
      final a = source.scenes.first.graphics[i],
          b = composed.scenes.first.graphics[i];
      expect(b.text, a.text);
      expect(b.duration, a.duration);
      expect(b.delay, a.delay);
      expect(b.visible, a.visible);
    }
    expect(
      composeOutput(
        reopened,
        reopened.outputVariants.last,
      ).settings.outputSize.width,
      1080,
    );
    expect(
      jsonEncode(source.scenes.first.graphics.map((g) => g.toJson()).toList()),
      before,
    );
  });
  test('stale outputs reject content changes but other versions do not invalidate them', () {
    final source = fixture(), v = fitOutput(fixture(), 1080, 1920);
    // Fixtures generate project/scene IDs; use the same source identity.
    final own = fitOutput(source, 1080, 1920);
    expect(
      () => composeOutput(source.copyWith(outputVariants: [v]), own),
      returnsNormally,
    );
    expect(
      () => composeOutput(
        source.copyWith(scenes: [source.scenes.first.copyWith(graphics: [])]),
        own,
      ),
      throwsA(isA<OutputValidationFailure>()),
    );
  });
  test(
    'missing duplicate out-of-frame and malformed placements fail safely',
    () {
      final p = fixture(), v = fitOutput(p, 1080, 1920), s = v.scenes.first;
      for (final placements in [
        s.placements.skip(1).toList(),
        [
          s.placements.first,
          ...s.placements.skip(1).map((_) => s.placements.first),
        ],
        [
          OutputPlacement(graphicId: 'a', x: -100, y: 0, scale: 1, rotation: 0),
          ...s.placements.skip(1),
        ],
      ]) {
        final bad = OutputVariant(
          id: v.id,
          name: v.name,
          width: v.width,
          height: v.height,
          sourceRevision: v.sourceRevision,
          scenes: [OutputScene(sceneId: s.sceneId, placements: placements)],
        );
        expect(
          () => composeOutput(p, bad),
          throwsA(isA<OutputValidationFailure>()),
        );
      }
    },
  );
  test('group member displacement cannot break a coherent group', () {
    final p = fixture(),
        v = fitOutput(p, 1080, 1920),
        s = v.scenes.first,
        a = s.placements.first;
    final bad = OutputVariant(
      id: v.id,
      name: v.name,
      width: v.width,
      height: v.height,
      sourceRevision: v.sourceRevision,
      scenes: [
        OutputScene(
          sceneId: s.sceneId,
          placements: [
            OutputPlacement(
              graphicId: a.graphicId,
              x: a.x + 1,
              y: a.y,
              scale: a.scale,
              rotation: a.rotation,
            ),
            ...s.placements.skip(1),
          ],
        ),
      ],
    );
    expect(
      () => composeOutput(p, bad),
      throwsA(isA<OutputValidationFailure>()),
    );
  });
  test(
    'source and derived planner keep exact scene and project duration',
    () async {
      final store = ArtworkStore(), p = fixture();
      try {
        final a = await ProjectPlan.build(p, store),
            b = await ProjectPlan.build(
              composeOutput(p, fitOutput(p, 1080, 1920)),
              store,
            );
        expect(b.duration, a.duration);
        expect(b.segments.first.plan.duration, a.segments.first.plan.duration);
      } finally {
        await store.dispose();
      }
    },
  );
  test('approval preserves other versions and is one undoable edit', () async {
    final store = ArtworkStore(), editor = EditorCubit(store);
    try {
      editor.load(fixture());
      final p = editor.state.project;
      final a = fitOutput(p, 1080, 1920), b = fitOutput(p, 1080, 1080);
      final operation = OutputVersionOperation(editor);
      operation.approve(a);
      operation.approve(b);
      expect(editor.state.project.outputVariants.length, 2);
      editor.undo();
      expect(editor.state.project.outputVariants.single.id, a.id);
      editor.redo();
      expect(editor.state.project.outputVariants.length, 2);
      operation.approve(a.renamed('Portrait review'));
      expect(editor.state.project.outputVariants.map((v) => v.id), [
        a.id,
        b.id,
      ]);
      operation.remove(a.id);
      expect(editor.state.project.outputVariants.single.id, b.id);
      final reopened = DoodleProject.decode(editor.state.project.encode());
      editor.load(reopened);
      operation.remove(b.id);
      expect(
        DoodleProject.decode(editor.state.project.encode()).outputVariants,
        isEmpty,
      );
    } finally {
      await editor.close();
      await store.dispose();
    }
  });
  test('AI planning uses typed visual capability and accepts only validated response', () async {
    final p = fixture(),
        v = fitOutput(p, 1080, 1920),
        ai = _Ai(v.scenes.first.toJson());
    final cubit = OutputDraftCubit(
      source: p,
      ai: ai,
      snapshot: (_) async => Uint8List(1),
    );
    await cubit.prepare(1080, 1920);
    expect(cubit.state.error, isNull);
    expect(cubit.state.draft, isNotNull);
    expect(p.outputVariants, isEmpty);
    await cubit.close();
  });
  test(
    'same aspect resolution keeps source composition and never calls AI',
    () async {
      final p = fixture();
      final ai = _Ai({});
      final cubit = OutputDraftCubit(
        source: p,
        ai: ai,
        snapshot: (_) async => Uint8List(1),
      );
      await cubit.prepare(3840, 2160);
      expect(ai.calls, 0);
      final composed = composeOutput(p, cubit.state.draft!);
      final ratio = composed.settings.size.width / p.settings.size.width;
      for (var i = 0; i < p.scenes.first.graphics.length; i++) {
        expect(
          composed.scenes.first.graphics[i].x,
          p.scenes.first.graphics[i].x * ratio,
        );
        expect(
          composed.scenes.first.graphics[i].y,
          p.scenes.first.graphics[i].y * ratio,
        );
      }
      await cubit.close();
    },
  );
  test(
    'generated camera preserves duration and rejects discontinuous paths',
    () {
      final p = fixture(), v = fitOutput(fixture(), 1080, 1920);
      final own = fitOutput(p, 1080, 1920);
      OutputVariant withCamera(OutputCamera camera) => OutputVariant(
        id: own.id,
        name: own.name,
        width: own.width,
        height: own.height,
        sourceRevision: own.sourceRevision,
        scenes: [
          OutputScene(
            sceneId: own.scenes.first.sceneId,
            placements: own.scenes.first.placements,
            cameras: [camera],
          ),
        ],
      );
      final size = composeOutput(p, own).settings.size;
      final camera = OutputCamera(
        start: 0,
        end: 1,
        fromX: size.width / 2,
        fromY: size.height / 2,
        toX: size.width / 2,
        toY: size.height / 2,
        fromZoom: 1,
        toZoom: 1,
      );
      final next = composeOutput(p, withCamera(camera));
      expect(next.scenes.first.cameras.single.end, 1);
      expect(
        next.scenes.first.graphics.first.duration,
        p.scenes.first.graphics.first.duration,
      );
      expect(
        () => composeOutput(
          p,
          withCamera(
            OutputCamera(
              start: 0,
              end: 1,
              fromX: size.width / 2,
              fromY: size.height / 2,
              toX: size.width / 2,
              toY: size.height / 2,
              fromZoom: 2,
              toZoom: 2,
            ),
          ),
        ),
        throwsA(isA<OutputValidationFailure>()),
      );
      expect(v.width, 1080);
    },
  );
  test(
    'shared narration updates do not stale layouts or change their geometry',
    () {
      final p = fixture(), v = fitOutput(fixture(), 1080, 1920);
      final own = fitOutput(p, 1080, 1920);
      const voice = AudioClip(
        name: 'new narration',
        data: 'original audio bytes',
        trimStart: 2,
        trimEnd: 8,
        volume: .7,
      );
      final updated = p.copyWith(
        music: voice,
        scenes: [p.scenes.first.copyWith(voiceover: voice)],
      );
      final composed = composeOutput(updated, own);
      expect(composed.music, same(voice));
      expect(composed.scenes.first.voiceover!.toJson(), voice.toJson());
      expect(outputRevision(updated), outputRevision(p));
      expect(
        composed.scenes.first.graphics.first.x,
        own.scenes.first.placements.first.x,
      );
      expect(v.width, 1080);
    },
  );
  test('another target size never replaces an existing approved output', () {
    final p = fixture(), old = fitOutput(fixture(), 1080, 1920);
    final own = fitOutput(p, 1080, 1920);
    expect(outputDraftId(own, 1080, 1920), own.id);
    expect(outputDraftId(own, 1080, 1080), isNull);
    final next = fitOutput(p, 1080, 1080, id: outputDraftId(own, 1080, 1080));
    expect(next.id, isNot(own.id));
    expect(old.height, 1920);
  });
  test(
    'local group resolution preserves offsets and unrelated hidden placement',
    () {
      final p = fixture(), v = fitOutput(p, 1080, 1920), s = v.scenes.first;
      final jitter = OutputScene(
        sceneId: s.sceneId,
        placements: [
          for (final item in s.placements)
            item.graphicId == 'b'
                ? OutputPlacement(
                    graphicId: item.graphicId,
                    x: item.x + 20,
                    y: item.y - 1,
                    scale: item.scale + .1,
                    rotation: item.rotation,
                  )
                : item,
        ],
      );
      final resolved = resolveOutputGroups(p.scenes.first, jitter);
      expect(resolved.placements[1].x, closeTo(s.placements[1].x, 1e-9));
      expect(resolved.placements[1].y, closeTo(s.placements[1].y, 1e-9));
      expect(resolved.placements.last, same(jitter.placements.last));
      expect(
        () => resolveOutputGroups(
          p.scenes.first,
          OutputScene(sceneId: s.sceneId, placements: []),
        ),
        throwsA(isA<OutputValidationFailure>()),
      );
    },
  );
  test('manual camera identity, disabled state and timing survive uniform adaptation', () {
    final raw = fixture();
    final camera = CameraMove(
      sourceJson: const {
        'FlutterFocusDisabled': true,
        'manualNote': 'retained',
      },
      start: .2,
      end: 2.1,
      ease: CameraEase.easeInOut,
    );
    final p = raw.copyWith(
      scenes: [
        raw.scenes.first.copyWith(cameras: [camera]),
      ],
    );
    final v = fitOutput(p, 1080, 1920), composed = composeOutput(p, v);
    final mapped = composed.scenes.first.cameras.single;
    expect(mapped.id, camera.id);
    expect(mapped.enabled, isFalse);
    expect(mapped.start, camera.start);
    expect(mapped.end, camera.end);
    expect(mapped.ease, camera.ease);
    expect(mapped.sourceJson['manualNote'], 'retained');
    final bad = OutputVariant(
      id: v.id,
      name: v.name,
      width: v.width,
      height: v.height,
      sourceRevision: v.sourceRevision,
      scenes: [
        OutputScene(
          sceneId: v.scenes.first.sceneId,
          placements: [
            for (final item in v.scenes.first.placements)
              item.graphicId == 'hidden'
                  ? OutputPlacement(
                      graphicId: item.graphicId,
                      x: item.x + 10,
                      y: item.y,
                      scale: item.scale,
                      rotation: item.rotation,
                    )
                  : item,
          ],
        ),
      ],
    );
    expect(
      () => composeOutput(p, bad),
      throwsA(isA<OutputValidationFailure>()),
    );
  });
  test(
    'empty names and approval after source edits fail without history changes',
    () async {
      final store = ArtworkStore(), editor = EditorCubit(store);
      try {
        editor.load(fixture());
        final p = editor.state.project,
            v = fitOutput(editor.state.project, 1080, 1920);
        expect(
          () => OutputVersionOperation(editor).approve(v.renamed('')),
          throwsA(isA<OutputValidationFailure>()),
        );
        expect(editor.state.project, same(p));
        editor.change(
          p.copyWith(scenes: [p.scenes.first.copyWith(graphics: [])]),
        );
        final changed = editor.state.project;
        expect(
          () => OutputVersionOperation(editor).approve(v),
          throwsA(isA<OutputValidationFailure>()),
        );
        expect(editor.state.project, same(changed));
      } finally {
        await editor.close();
        await store.dispose();
      }
    },
  );
  test('visual rejection is bounded and never approves a draft', () async {
    final p = fixture(), v = fitOutput(fixture(), 1080, 1920);
    final valid = fitOutput(p, 1080, 1920);
    final ai = _ReviewAi(valid.scenes.first.toJson());
    final cubit = OutputDraftCubit(
      source: p,
      ai: ai,
      snapshot: (_) async => Uint8List(1),
      reviewSnapshot: (_, i) async => Uint8List(1),
    );
    await cubit.prepare(1080, 1920);
    expect(cubit.state.draft, isNull);
    expect(cubit.state.error, isNotNull);
    expect(ai.calls, 4);
    expect(v.width, 1080);
    await cubit.close();
  });
  test('a cancelled in-flight proposal cannot reappear', () async {
    final p = fixture(), gate = Completer<Map<String, dynamic>>();
    final ai = _DelayedAi(gate);
    final cubit = OutputDraftCubit(
      source: p,
      ai: ai,
      snapshot: (_) async => Uint8List(1),
    );
    final pending = cubit.prepare(1080, 1920);
    while (ai.calls == 0) {
      await Future<void>.delayed(Duration.zero);
    }
    await cubit.cancel();
    gate.complete(fitOutput(p, 1080, 1920).scenes.first.toJson());
    await pending;
    expect(cubit.state.draft, isNull);
    expect(cubit.state.busy, isFalse);
    await cubit.close();
  });
  test('invalid AI response cannot replace saved output', () async {
    final p = fixture(), ai = _Ai({'placements': [], 'cameras': []});
    final cubit = OutputDraftCubit(
      source: p,
      ai: ai,
      snapshot: (_) async => Uint8List(1),
    );
    await cubit.prepare(1080, 1920);
    expect(cubit.state.error, isNotNull);
    expect(cubit.state.draft, isNull);
    expect(ai.calls, 2);
    await cubit.close();
  });
}

class _Ai implements StudioAi, VisualStudioAi {
  _Ai(this.response);
  final Map<String, dynamic> response;
  int calls = 0;
  @override
  Future<StudioConnection> connect() async =>
      const StudioConnection(signedIn: true, model: 'test');
  @override
  Future<Map<String, dynamic>> generateVisual({
    required String instructions,
    required String prompt,
    required Map<String, dynamic> schema,
    required String model,
    required Uint8List image,
  }) async {
    calls++;
    return response;
  }

  @override
  Future<Map<String, dynamic>> generate({
    required String instructions,
    required String prompt,
    required Map<String, dynamic> schema,
    required String model,
    String effort = '',
  }) async => response;
  @override
  Future<void> cancel() async {}
  @override
  Future<void> close() async {}
  @override
  Future<void> login() async {}
  @override
  Future<void> logout() async {}
  @override
  Stream<bool> get accountChanges => const Stream.empty();
  @override
  int get inputTokens => 0;
  @override
  int get outputTokens => 0;
}

class _ReviewAi extends _Ai {
  _ReviewAi(super.response);
  @override
  Future<Map<String, dynamic>> generateVisual({
    required String instructions,
    required String prompt,
    required Map<String, dynamic> schema,
    required String model,
    required Uint8List image,
  }) async {
    calls++;
    return schema['properties'] is Map &&
            (schema['properties'] as Map).containsKey('approved')
        ? {'approved': false, 'issues': 'Detached decoration'}
        : response;
  }
}

class _DelayedAi extends _Ai {
  _DelayedAi(this.gate) : super({});
  final Completer<Map<String, dynamic>> gate;
  @override
  Future<Map<String, dynamic>> generateVisual({
    required String instructions,
    required String prompt,
    required Map<String, dynamic> schema,
    required String model,
    required Uint8List image,
  }) {
    calls++;
    return gate.future;
  }
}
