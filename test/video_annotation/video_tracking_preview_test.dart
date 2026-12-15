import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/video_annotation/domain/sessions/video_document_cubit.dart';
import 'package:mbsketch/features/video_annotation/domain/tracking/video_tracking_review.dart';
import 'package:mbsketch/features/video_annotation/presentation/tracking_review/video_tracking_preview.dart';

import 'video_ink_plan_test.dart' as fixture;
import 'video_tracking_review_test.dart' show ReviewEngine;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('prepared tracking preview borrows artwork and never commits document history', () async {
    final store = ArtworkStore(), owner = VideoDocumentCubit(fixture.fixture());
    final review = VideoTrackingReview.existingTarget(
      owner: owner,
      engine: ReviewEngine(),
      targetId: 'target',
    );
    final preview = VideoTrackingPreview(review: review, artwork: store);
    addTearDown(() async {
      await preview.close();
      await review.close();
      store.dispose();
      await owner.close();
    });
    await preview.refresh();
    final artwork = preview.ink.state.plan!.ink.single.plan.artwork;
    owner.commit(owner.state.document.copyWith(title: 'unrelated'));
    await preview.refresh();
    expect(preview.ink.state.plan!.ink.single.plan.artwork, same(artwork));
    expect(preview.ink.state.plan!.document.title, 'unrelated');
    expect(owner.state.revision, 1);
    await preview.close();
    await preview.close();
    expect(store.isDisposed, isFalse);
    expect(owner.isClosed, isFalse);
    expect(review.analysis.isClosed, isFalse);
  });
}
