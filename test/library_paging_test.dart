import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/library/presentation/library_manager/library_manager.dart';

void main() {
  test(
    'search resets expanded batches while equivalent queries preserve them',
    () async {
      final cubit = LibrarySearchCubit();
      expect(cubit.state.limit, 20);
      cubit.loadMore();
      expect(cubit.state.limit, 40);
      cubit.search(' Arabic ');
      expect(cubit.state.query, 'arabic');
      expect(cubit.state.limit, 20);
      cubit.loadMore();
      cubit.search('ARABIC');
      expect(cubit.state.limit, 40);
      cubit.search('');
      expect(cubit.state.limit, 20);
      await cubit.close();
    },
  );
}
