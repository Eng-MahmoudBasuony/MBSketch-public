import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/video_annotation/domain/sessions/video_document_cubit.dart';
import 'package:mbsketch/features/video_annotation/presentation/workspace/video_selection_cubit.dart';

import 'video_ink_plan_test.dart' as fixture;

void main() {
  test('selection survives unrelated changes, clears removal and never edits history', () async {
    final owner = VideoDocumentCubit(fixture.fixture());
    final selection = VideoSelectionCubit(owner);
    final id = owner.state.document.annotations.single.id;
    selection.select(id);
    selection.select(id);
    expect(owner.state.revision, 0);
    expect(() => selection.select('unknown'), throwsArgumentError);
    owner.commit(owner.state.document.copyWith(title: 'Unrelated edit'));
    await Future<void>.delayed(Duration.zero);
    expect(selection.state, id);
    owner.commit(owner.state.document.copyWith(annotations: []));
    await Future<void>.delayed(Duration.zero);
    expect(selection.state, isNull);
    owner.undo();
    await Future<void>.delayed(Duration.zero);
    expect(selection.state, isNull);
    await selection.close();
    expect(owner.isClosed, isFalse);
    await owner.close();
  });
}
