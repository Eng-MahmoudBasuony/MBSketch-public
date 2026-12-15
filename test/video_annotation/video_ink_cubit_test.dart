import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/video_annotation/presentation/workspace/video_ink_cubit.dart';

import 'video_ink_plan_test.dart' as fixture;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'preparation rejects superseded work without disposing borrowed artwork',
    () async {
      final store = ArtworkStore();
      addTearDown(store.dispose);
      final cubit = VideoInkCubit(store);
      final first = fixture.fixture();
      final updated = first.copyWith(title: 'latest');
      final old = cubit.prepare(first);
      final current = cubit.prepare(updated);
      await Future.wait([old, current]);
      expect(cubit.state.plan!.document, same(updated));
      expect(cubit.state.error, isNull);
      final prepared = cubit.state.plan;
      await cubit.prepare(updated);
      expect(cubit.state.plan, same(prepared));
      await cubit.close();
      expect(store.isDisposed, isFalse);
    },
  );
}
