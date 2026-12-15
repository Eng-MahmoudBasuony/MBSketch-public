import 'dart:async';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/video_annotation/domain/video_annotation_edits.dart';
import 'package:mbsketch/features/video_annotation/domain/sessions/video_document_cubit.dart';
import 'package:mbsketch/features/video_annotation/presentation/library/video_library_draft_cubit.dart';
import 'package:mbsketch/features/video_annotation/domain/sessions/video_playback_cubit.dart';
import 'package:mbsketch/features/video_annotation/domain/annotation_timing.dart';

import 'video_ink_plan_test.dart' as fixture;
import 'video_playback_cubit_test.dart' as fake;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('library placement copies payload and maps zoom; one Undo preserves source and existing marks', () {
    final original = fixture.fixture();
    final owner = VideoDocumentCubit(original);
    addTearDown(owner.close);
    final anchor = VideoDrawingAnchor.capture(
      original,
      fixture.ms(40),
      targetId: 'target',
    );
    final asset = Graphic(
      id: 'library',
      name: 'مرجع',
      groupId: 'saved-group',
      visible: false,
      locked: true,
      width: 200,
      height: 100,
      rotation: .1,
      svg: original.annotations.single.graphic.svg,
      sourceJson: const {'extra': 'retained'},
      fontData: 'font',
      fontSize: 24,
    );
    final timing = AnnotationTiming(
      start: fixture.ms(60),
      drawDuration: fixture.ms(500),
    );
    final next = VideoAnnotationEdits.addGraphic(
      document: original,
      anchor: anchor,
      graphic: asset,
      displayedBounds: const Rect.fromLTWH(200, 300, 240, 120),
      timing: timing,
    );
    final inserted = next.annotations.last;
    expect(inserted.id, isNot(asset.id));
    expect(inserted.targetId, 'target');
    expect(inserted.graphic.width, closeTo(200, 1e-9));
    expect(inserted.graphic.height, closeTo(100, 1e-9));
    expect(inserted.graphic.x, closeTo(150, 1e-9));
    expect(inserted.graphic.y, closeTo(258.333333333, 1e-8));
    expect(inserted.graphic.rotation, .1);
    expect(inserted.graphic.fontSize, 24);
    expect(inserted.graphic.svg, asset.svg);
    expect(inserted.graphic.fontData, asset.fontData);
    expect(inserted.graphic.sourceJson, asset.sourceJson);
    expect(inserted.graphic.groupId, isNull);
    expect(inserted.graphic.visible, isTrue);
    expect(inserted.graphic.locked, isFalse);
    expect(asset.visible, isFalse);
    expect(asset.locked, isTrue);
    expect(inserted.timing, same(timing));
    expect(next.source, same(original.source));
    expect(next.targets, same(original.targets));
    expect(next.annotations.first, same(original.annotations.first));
    owner.commit(next);
    owner.undo();
    expect(owner.state.document, same(original));
    owner.redo();
    expect(owner.state.document, same(next));
    for (final rect in [
      Rect.zero,
      const Rect.fromLTWH(-1, 0, 20, 20),
      const Rect.fromLTWH(1900, 0, 100, 20),
    ]) {
      expect(
        () => VideoAnnotationEdits.addGraphic(
          document: original,
          anchor: anchor,
          graphic: asset,
          displayedBounds: rect,
          timing: timing,
        ),
        throwsArgumentError,
      );
    }
  });

  test('draft placement keeps aspect, ignores superseded loads and rejects seek or intervening edits', () async {
    final original = fixture.fixture();
    final owner = VideoDocumentCubit(original);
    final playback = VideoPlaybackCubit(fake.Player());
    final store = ArtworkStore();
    await playback.load(original.source);
    await playback.seekTo(fixture.ms(40));
    final draft = VideoLibraryDraftCubit(
      owner: owner,
      playback: playback,
      artwork: store,
      anchor: VideoDrawingAnchor.capture(
        original,
        fixture.ms(40),
        targetId: 'target',
      ),
      clock: fixture.ms(40),
    );
    addTearDown(() async {
      await draft.close();
      await playback.close();
      await owner.close();
      await store.dispose();
    });
    final asset = original.annotations.single.graphic;
    final delayed = Completer<Graphic>();
    final obsolete = draft.choose(() => delayed.future);
    await draft.choose(() async => asset);
    delayed.complete(asset.copyWith(name: 'obsolete'));
    await obsolete;
    expect(draft.state.graphic, same(asset));
    draft.place(const Rect.fromLTWH(100, 100, 600, 200));
    expect(draft.state.bounds, const Rect.fromLTWH(100, 160, 600, 80));
    expect(owner.state.revision, 0);
    expect(
      draft.apply(
        AnnotationTiming(start: fixture.ms(40), drawDuration: fixture.ms(500)),
      ),
      isTrue,
    );
    expect(owner.state.revision, 1);
    owner.undo();
    expect(owner.state.document, same(original));
    expect(
      () => draft.apply(
        AnnotationTiming(start: fixture.ms(40), drawDuration: fixture.ms(500)),
      ),
      throwsStateError,
    );
  });

  test('close during asset read never disposes borrowed owners or applies late artwork', () async {
    final original = fixture.fixture();
    final owner = VideoDocumentCubit(original);
    final playback = VideoPlaybackCubit(fake.Player());
    final store = ArtworkStore();
    await playback.load(original.source);
    final draft = VideoLibraryDraftCubit(
      owner: owner,
      playback: playback,
      artwork: store,
      anchor: VideoDrawingAnchor.capture(original, Duration.zero),
      clock: Duration.zero,
    );
    final deferred = Completer<Graphic>();
    final loading = draft.choose(() => deferred.future);
    await draft.close();
    deferred.complete(original.annotations.single.graphic);
    await loading;
    expect(owner.state.document, same(original));
    expect(owner.isClosed, isFalse);
    expect(playback.isClosed, isFalse);
    expect(store.isDisposed, isFalse);
    await playback.close();
    await owner.close();
    await store.dispose();
  });
}
