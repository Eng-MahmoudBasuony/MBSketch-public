import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/audio_timeline.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/features/focus/domain/focus_effect.dart';
import 'package:mbsketch/features/segment_preview/domain/preview_range.dart';
import 'package:mbsketch/features/timeline_view/domain/sessions/playback_scope_cubit.dart';
import 'package:mbsketch/features/timeline_view/presentation/timeline/timeline_view_cubit.dart';
import 'package:mbsketch/features/timeline_view/presentation/timeline/timeline_time_label.dart';

void main() {
  test('selected narration follows its shared region through trim reorder and removal', () async {
    final scope = PlaybackScopeCubit();
    addTearDown(scope.close);
    final placements = [
      SceneAudioClip(
        id: 'a',
        clip: const AudioClip(name: 'first.m4a', data: '', trimStart: 1),
        start: 0,
        sourceDuration: 5,
      ),
      SceneAudioClip(
        id: 'b',
        clip: const AudioClip(name: 'second.m4a', data: '', trimEnd: 3),
        start: 6,
        sourceDuration: 8,
      ),
    ];
    final scene = Scene(id: 's', audioClips: placements, holdDuration: 12);
    final project = DoodleProject(
      scenes: [
        Scene(id: 'prior', holdDuration: 4),
        scene,
      ],
    );
    final plan = await ProjectPlan.build(project, ArtworkStore());
    scope.reconcile(plan, 's', {});
    scope.chooseClip(PlaybackTarget.voiceover, 's', audioClipId: 'b');
    final region = resolveAudioRegions(plan).last;
    expect(scope.state.name, 'second.m4a');
    expect(scope.state.range!.start, region.start);
    expect(scope.state.range!.end, region.start + region.duration);
    expect(scope.state.audioClipId, 'b');
    expect(scope.state.copyWith(), scope.state);
    expect(scope.state.copyWith().hashCode, scope.state.hashCode);
    expect(scope.state.copyWith(audioClipId: null).audioClipId, isNull);
    expect(scope.state.copyWith(audioClipId: 'a'), isNot(scope.state));
    final changed = project.copyWith(
      scenes: [
        project.scenes.first,
        scene.copyWith(
          audioClips: [
            placements.last.copyWith(start: 0),
            placements.first.copyWith(start: 3),
          ],
        ),
      ],
    );
    scope.reconcile(await ProjectPlan.build(changed, ArtworkStore()), 's', {});
    expect(scope.state.name, 'second.m4a');
    expect(scope.state.range!.start, 4);
    expect(scope.state.range!.end, 7);
    scope.reconcile(
      await ProjectPlan.build(
        changed.copyWith(
          scenes: [
            changed.scenes.first,
            scene.copyWith(audioClips: [placements.first]),
          ],
        ),
        ArtworkStore(),
      ),
      's',
      {},
    );
    expect(scope.state.playable, isFalse);
    scope.chooseClip(PlaybackTarget.voiceover, 's');
    expect(scope.state.playable, isTrue);
    expect(scope.state.name, 'first.m4a');
  });
  test('immutable equality, nullable clearing and precise display labels', () {
    final ids = {'a'};
    final s = PlaybackScopeState(
      ids: ids,
      sceneId: 'scene',
      cameraId: 'camera',
      range: const PreviewRange(1, 2),
      reason: 'reason',
    );
    ids.add('b');
    expect(s.ids, {'a'});
    expect(() => s.ids.add('b'), throwsUnsupportedError);
    expect(s.copyWith(), s);
    expect(s.copyWith().hashCode, s.hashCode);
    final cleared = s.copyWith(
      sceneId: null,
      cameraId: null,
      range: null,
      reason: null,
    );
    expect(cleared.sceneId, isNull);
    expect(cleared.cameraId, isNull);
    expect(cleared.range, isNull);
    expect(cleared.reason, isNull);
    expect(s.copyWith(loop: true), isNot(s));
    expect(timelineTimeLabel(59.999), '01:00.00');
    expect(timelineTimeLabel(122.5), '02:02.50');
  });

  test(
    'three global ranges, inside/outside/end starts and display isolation',
    () async {
      final art = ArtworkStore(),
          scope = PlaybackScopeCubit(),
          view = TimelineViewCubit();
      addTearDown(art.dispose);
      addTearDown(scope.close);
      addTearDown(view.close);
      Graphic g(String id, double delay, double duration) => Graphic(
        id: id,
        name: id,
        delay: delay,
        duration: duration,
        svg: '<svg width="100" height="100"><path d="M0 0L100 100"/></svg>',
      );
      final scene = Scene(
        id: 'later',
        name: 'Later scene',
        graphics: [g('first', 0, 3), g('target', 1, 2)],
        holdDuration: 2,
      );
      final project = DoodleProject(
        settings: const ProjectSettings(
          transition: Transition.crossfade,
          transitionDuration: .5,
        ),
        scenes: [
          Scene(id: 'early', graphics: [g('early', 0, 5)]),
          scene,
        ],
        music: const AudioClip(name: 'music', data: '', trimStart: 2),
      );
      final encoded = project.encode(),
          plan = await ProjectPlan.build(project, art);
      scope.reconcile(plan, scene.id, {'target'});
      expect(scope.state.mode, PlaybackScope.project);
      expect(scope.state.range!.start, 0);
      expect(scope.state.range!.end, plan.duration);
      scope.choose(PlaybackScope.scene, scene.id, {'target'});
      final segment = plan.segments[1], range = scope.state.range!;
      expect(range.start, segment.start);
      expect(range.end, segment.end);
      expect(scope.state.name, scene.name);
      expect(scope.state.startAt(range.start + .2), range.start + .2);
      for (final t in [-1.0, range.end, range.end + 2]) {
        expect(scope.state.startAt(t), range.start);
      }
      scope.setLoop(true);
      final intent = scope.state;
      view.configure(plan.duration);
      view.fit(TimelineFit.scene, range.start, range.end);
      view.zoom(.2);
      view.pan(0);
      view.configure(plan.duration);
      expect(scope.state, same(intent));
      expect(scope.state.loop, true);
      // Shared global plan keeps project music at its elapsed source position.
      expect(
        resolveAudioRegions(plan).first.sourceTime(range.start + .2),
        range.start + .2 + 2,
      );
      scope.choose(PlaybackScope.selection, scene.id, {'target'});
      expect(scope.state.range!.start, segment.contentStart + 3.5);
      expect(scope.state.range!.end, segment.contentStart + 6.5);
      scope.adjust(
        PreviewRange(
          segment.contentStart + 4,
          segment.contentStart + 5,
          before: .2,
          after: .3,
          loop: true,
        ),
      );
      final adjusted = scope.state;
      scope.reconcile(plan, scene.id, {'target'});
      expect(scope.state, same(adjusted));
      scope.choose(PlaybackScope.project, scene.id, {});
      expect(scope.state.range!.start, 0);
      expect(scope.state.range!.end, plan.duration);
      expect(scope.state.loop, true);
      scope.choose(PlaybackScope.selection, scene.id, {});
      expect(scope.state.mode, PlaybackScope.selection);
      expect(scope.state.range, isNull);
      expect(scope.state.reason, isNotNull);
      expect(project.encode(), encoded);
      expect(DoodleProject.decode(encoded).encode(), encoded);
    },
  );

  test('clip targets resolve globally; removal, disabled focus and retiming invalidate old range', () async {
    final art = ArtworkStore(), scope = PlaybackScopeCubit();
    addTearDown(art.dispose);
    addTearDown(scope.close);
    final g = Graphic(
      id: 'g',
      name: 'Caption',
      duration: 2,
      svg: '<svg width="100" height="50"><path d="M0 0L100 50"/></svg>',
    );
    final scene = Scene(
      id: 's',
      graphics: [g],
      holdDuration: 1,
      voiceover: const AudioClip(name: 'narration', data: '', trimStart: 1),
    );
    final cameras = const FocusEffect(
      id: 'f',
      targetId: 'g',
      start: 2,
      transition: 1,
      hold: 1,
      returnToStart: true,
      returnDuration: 1,
    ).compile(scene, const ProjectSettings());
    final project = DoodleProject(
      scenes: [
        Scene(id: 'prior', holdDuration: 4),
        scene.copyWith(cameras: cameras),
      ],
      music: const AudioClip(name: 'drawing', data: '', drawingOnly: true),
    );
    final plan = await ProjectPlan.build(project, art);
    scope.reconcile(plan, 's', {'g'});
    scope.chooseClip(PlaybackTarget.camera, 's', cameraId: cameras.first.id);
    expect(scope.state.name, 'Caption');
    expect(scope.state.range!.start, 5.5);
    expect(scope.state.range!.end, 9.5);
    final margins = scope.withMargins(.1, .1);
    expect(margins.start, 5.9);
    scope.chooseClip(PlaybackTarget.voiceover, 's');
    expect(scope.state.name, 'narration');
    expect(scope.state.range!.start, 4);
    expect(scope.state.range!.end, plan.duration);
    scope.chooseClip(PlaybackTarget.music, 's');
    expect(scope.state.range!.start, 0);
    expect(scope.state.name, 'drawing');
    scope.chooseClip(PlaybackTarget.camera, 's', cameraId: cameras.first.id);
    final disabled = project.copyWith(
      scenes: [
        project.scenes.first,
        project.scenes.last.copyWith(
          cameras: FocusEffect.setEnabled(project.scenes.last, 'f', false),
        ),
      ],
    );
    scope.reconcile(await ProjectPlan.build(disabled, art), 's', {'g'});
    expect(scope.state.mode, PlaybackScope.selection);
    expect(scope.state.range, isNull);
    scope.choose(PlaybackScope.scene, 's', {});
    scope.reconcile(
      await ProjectPlan.build(
        project.copyWith(scenes: [project.scenes.first]),
        art,
      ),
      's',
      {},
    );
    expect(scope.state.range, isNull);
    expect(scope.state.mode, PlaybackScope.scene);
  });
}
