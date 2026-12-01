import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/video_annotation/domain/video_source.dart';
import 'package:mbsketch/features/video_annotation/application/video_document_cubit.dart';
import 'package:mbsketch/features/video_annotation/presentation/timing_editor/video_timing_draft_cubit.dart';
import 'package:mbsketch/features/video_annotation/application/video_annotation_edits.dart';
import 'package:mbsketch/features/video_annotation/domain/annotation_timing.dart';
import 'package:mbsketch/features/video_annotation/domain/video_annotation_document.dart';

import 'video_document_test.dart' as fixture;

void main() {
  test('timing draft reports overflow without truncation; explicit apply retains artwork and one Undo', () async {
    final document = fixture.document(),
        owner = VideoDocumentCubit(fixture.document());
    final original = owner.state.document.annotations.single;
    final draft = VideoTimingDraftCubit(owner: owner, annotation: original);
    addTearDown(() async {
      await draft.close();
      await owner.close();
    });
    final timing = AnnotationTiming(
      start: fixture.us(75000),
      drawDuration: fixture.us(40000),
      hold: fixture.us(10000),
      exitDuration: fixture.us(10000),
    );
    draft.update(timing);
    expect(owner.state.revision, 0);
    expect(
      draft.state.conflicts.single.kind,
      AnnotationConflictKind.exceedsVideo,
    );
    owner.commit(owner.state.document.copyWith(title: 'edited title'));
    final beforeApply = owner.state.document;
    expect(draft.apply(), isTrue);
    final committed = owner.state.document.annotations.single;
    expect(committed.timing, same(timing));
    expect(committed.targetId, original.targetId);
    expect(committed.exitMotion, original.exitMotion);
    expect(committed.graphic.id, original.graphic.id);
    expect(owner.state.document.title, 'edited title');
    expect(owner.state.document.source, same(beforeApply.source));
    expect(document.annotations.single.timing.drawDuration, fixture.us(13000));
    owner.undo();
    expect(owner.state.document, same(beforeApply));
    owner.redo();
    expect(owner.state.document.annotations.single.timing, same(timing));
    expect(() => draft.apply(), throwsStateError);
  });
  test(
    'no-op creates no history; removed annotation cannot be overwritten',
    () async {
      final owner = VideoDocumentCubit(fixture.document());
      final original = owner.state.document.annotations.single;
      final draft = VideoTimingDraftCubit(owner: owner, annotation: original);
      addTearDown(() async {
        await draft.close();
        await owner.close();
      });
      expect(draft.apply(), isFalse);
      expect(owner.state.canUndo, isFalse);
      owner.commit(
        VideoAnnotationEdits.remove(owner.state.document, original.id),
      );
      expect(() => draft.apply(), throwsStateError);
    },
  );
  test('rapid field intents retain each other; relink invalidates open timing draft', () async {
    final owner = VideoDocumentCubit(fixture.document());
    final draft = VideoTimingDraftCubit(
      owner: owner,
      annotation: owner.state.document.annotations.single,
    );
    addTearDown(() async {
      await draft.close();
      await owner.close();
    });
    draft.edit(drawDuration: fixture.us(30000));
    draft.edit(disappear: true);
    draft.edit(hold: fixture.us(10000));
    expect(draft.state.timing.drawDuration, fixture.us(30000));
    expect(draft.state.timing.hold, fixture.us(10000));
    final source = owner.state.document.source;
    owner.relinkSource(
      VideoSource(
        path: '/relocated.mov',
        fingerprint: source.fingerprint,
        width: source.width,
        height: source.height,
        duration: source.duration,
        frameTimes: source.frameTimes,
        frameTicks: source.frameTicks,
      ),
    );
    final before = owner.state.document;
    expect(() => draft.apply(), throwsStateError);
    expect(owner.state.document, same(before));
  });
  test('locked annotation timing cannot be changed', () {
    final current = fixture.document();
    final item = current.annotations.single;
    final locked = current.copyWith(
      annotations: [
        VideoAnnotation(
          graphic: item.graphic.copyWith(locked: true),
          timing: item.timing,
          targetId: item.targetId,
        ),
      ],
    );
    expect(
      () => VideoAnnotationEdits.retime(
        locked,
        item.id,
        AnnotationTiming(start: Duration.zero, drawDuration: fixture.us(20000)),
      ),
      throwsStateError,
    );
    expect(locked.annotations.single.timing, same(item.timing));
  });
}
