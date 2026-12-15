import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/reference_studio/domain/reference_document.dart';
import 'package:mbsketch/features/reference_studio/domain/reference_document_edits.dart';

void main() {
  test(
    'approval promotes only the selected candidate and retires its old trace',
    () {
      final previous = ReferenceBoard(
        title: 'Previous',
        prompt: '',
        candidate: 'other',
      );
      final selected = ReferenceBoard(
        title: 'Current',
        prompt: '',
        image: 'original',
        candidate: 'replacement',
        independentCandidate: true,
        editableScene: Scene(),
        wholeSvg: 'old trace',
      );
      final draft = ReferenceDocument(
        boards: [previous, selected],
        sceneTransition: 3,
      );
      final edited = draft.approveBoard(selected.id);
      expect(edited.boards.first, same(previous));
      expect(edited.sceneTransition, 3);
      final approved = edited.boards.last;
      expect(approved.id, selected.id);
      expect(approved.approved, isTrue);
      expect(approved.independentAnimation, isTrue);
      expect(approved.image, 'replacement');
      expect(approved.candidate, isNull);
      expect(approved.wholeSvg, isNull);
      expect(approved.editableScene, isNull);
      expect(selected.image, 'original');
      expect(selected.wholeSvg, 'old trace');
    },
  );

  test('manual region edits reject an invalid crop without changing the approved board', () {
    final board = ReferenceBoard(
      title: 'Current',
      prompt: '',
      image: 'approved',
      approved: true,
    );
    final draft = ReferenceDocument(boards: [board]);
    expect(
      () =>
          draft.addRegion(board.id, 'Crop', const Rect.fromLTWH(.8, 0, .5, .5)),
      throwsFormatException,
    );
    final updated = draft.addRegion(
      board.id,
      ' Crop ',
      const Rect.fromLTWH(.5, 0, .5, .5),
    );
    final part = updated.boards.single.parts.single;
    expect(part.name, 'Crop');
    expect(board.parts, isEmpty);
    final reverted = updated.removeRegion(board.id, part.id);
    expect(reverted.toJson(), draft.toJson());
    expect(updated.boards.single.parts.single, same(part));
  });
}
