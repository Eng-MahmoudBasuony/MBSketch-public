import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/video_annotation/domain/video_annotation_edits.dart';
import 'package:mbsketch/features/video_annotation/domain/sessions/video_document_cubit.dart';
import 'package:mbsketch/features/video_annotation/presentation/workspace/video_geometry_draft_cubit.dart';
import 'package:mbsketch/features/video_annotation/domain/video_annotation_document.dart';

import 'video_ink_plan_test.dart' as fixture;
import 'video_workspace_import_test.dart' show movedSource;

void main() {
  test('geometry draft preserves target artwork and timing; apply one Undo retains unrelated edits', () async {
    final original = fixture.fixture();
    final document = VideoDocumentCubit(original);
    final annotation = original.annotations.single;
    final draft = VideoGeometryDraftCubit(
      owner: document,
      annotation: annotation,
    );
    draft.edit(x: 40);
    draft.edit(y: 60, width: 200, height: 50, rotation: .2);
    expect(document.state.document, same(original));
    expect(document.state.canUndo, isFalse);
    document.commit(original.copyWith(title: 'Unrelated title edit'));
    expect(draft.apply(), isTrue);
    final applied = document.state.document.annotations.single;
    expect(applied.id, annotation.id);
    expect(applied.graphic.svg, annotation.graphic.svg);
    expect(applied.graphic.sourceJson, annotation.graphic.sourceJson);
    expect(applied.graphic.fontData, annotation.graphic.fontData);
    expect(applied.timing, same(annotation.timing));
    expect(applied.targetId, annotation.targetId);
    expect(applied.exitMotion, annotation.exitMotion);
    expect(applied.exitDirection, annotation.exitDirection);
    expect(document.state.document.targets, same(original.targets));
    expect(document.state.document.title, 'Unrelated title edit');
    expect(applied.graphic.x, 40);
    expect(applied.graphic.y, 60);
    expect(applied.graphic.width, 200);
    expect(applied.graphic.height, 50);
    expect(applied.graphic.rotation, .2);
    document.undo();
    expect(document.state.document.annotations.single, same(annotation));
    expect(document.state.document.title, 'Unrelated title edit');
    document.redo();
    expect(document.state.document.annotations.single, same(applied));
    await draft.close();
    expect(document.isClosed, isFalse);
    await document.close();
  });

  test('invalid geometry and locked annotation reject edits; cancelled or reset drafts add no history', () async {
    final original = fixture.fixture(),
        annotation = fixture.fixture().annotations.single;
    final document = VideoDocumentCubit(original);
    final draft = VideoGeometryDraftCubit(
      owner: document,
      annotation: original.annotations.single,
    );
    for (final value in [double.nan, double.infinity, -1.0, 0.0]) {
      expect(() => draft.edit(width: value), throwsArgumentError);
    }
    expect(() => draft.edit(x: double.nan), throwsArgumentError);
    draft.edit(x: 900);
    draft.edit(x: original.annotations.single.graphic.x);
    expect(draft.apply(), isFalse);
    expect(document.state.revision, 0);
    expect(document.state.canUndo, isFalse);
    draft.edit(y: 900);
    await draft.close();
    expect(document.state.document, same(original));
    final locked = VideoAnnotation(
      graphic: annotation.graphic.copyWith(locked: true),
      timing: annotation.timing,
      targetId: annotation.targetId,
    );
    expect(
      () => VideoAnnotationEdits.changeGeometry(locked, x: 2),
      throwsStateError,
    );
    await document.close();
  });

  test('intervening item edit or source relink rejects stale geometry without overwriting', () async {
    for (final relink in [false, true]) {
      final original = fixture.fixture(),
          document = VideoDocumentCubit(fixture.fixture());
      final annotation = document.state.document.annotations.single;
      final draft = VideoGeometryDraftCubit(
        owner: document,
        annotation: annotation,
      );
      draft.edit(x: 30);
      if (relink) {
        document.relinkSource(movedSource(original.source, '/moved/video.mov'));
      } else {
        document.commit(
          document.state.document.copyWith(
            annotations: [
              VideoAnnotationEdits.changeGeometry(
                annotation,
                x: annotation.graphic.x + 10,
              ),
            ],
          ),
        );
      }
      final current = document.state.document;
      expect(draft.apply, throwsStateError);
      expect(document.state.document, same(current));
      await draft.close();
      await document.close();
    }
  });
}
