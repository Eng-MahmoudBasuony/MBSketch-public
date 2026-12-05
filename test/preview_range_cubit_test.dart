import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/features/segment_preview/domain/preview_range.dart';
import 'package:mbsketch/features/segment_preview/presentation/preview_range/preview_range_cubit.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ArtworkStore store;
  late ProjectPlan plan;
  setUp(() async {
    store = ArtworkStore();
    plan = await ProjectPlan.build(
      DoodleProject(scenes: [Scene(holdDuration: 3)]),
      store,
    );
  });
  tearDown(() => store.dispose());

  PreviewRangeCubit draft({PreviewRange Function(double, double)? resolve}) =>
      PreviewRangeCubit(
        plan: plan,
        sceneIndex: 0,
        selection: const {},
        initial: const PreviewRange(0, 3),
        resolveMargins: resolve,
      );

  test(
    'invalid typed buffers preserve last range and exact endpoint tolerance',
    () async {
      final cubit = draft();
      final initial = cubit.state.range;
      for (final text in ['', 'NaN', 'Infinity', '-1', '4']) {
        expect(cubit.typed(text, '3'), false);
        expect(cubit.state.range, same(initial));
      }
      expect(
        cubit.validateEndpoint('NaN', isStart: true, startText: '0'),
        PreviewEndpointError.invalidTime,
      );
      expect(
        cubit.validateEndpoint('1.05', isStart: false, startText: '1'),
        PreviewEndpointError.endBeforeStart,
      );
      expect(cubit.typed('1', '1.10'), true);
      expect(cubit.state.range.duration, closeTo(.1, 1e-9));
      expect(cubit.typed('1', '3.005'), true);
      expect(cubit.state.range.end, 3);
      expect(cubit.typed('1', '3.006'), false);
      await cubit.close();
      expect(cubit.finish(), isNull);
    },
  );

  test('margin failure keeps range and loop but updates margins until successful retry', () async {
    var fail = true;
    final cubit = draft(
      resolve: (before, after) {
        if (fail) throw const FormatException('Invalid preview margin.');
        return PreviewRange(before, 3 - after);
      },
    );
    cubit.loop(true);
    final original = cubit.state.range;
    cubit.margins(before: 1);
    expect(cubit.state.range, same(original));
    expect(cubit.state.before, 1);
    expect(cubit.state.error, 'Invalid preview margin.');
    expect(cubit.finish(), isNull);
    cubit.loop(false);
    expect(cubit.state.error, isNotNull);
    fail = false;
    cubit.margins(after: .2);
    expect(cubit.state.range.start, 1);
    expect(cubit.state.range.end, 2.8);
    expect(cubit.state.error, isNull);
    expect(cubit.finish(), isNotNull);
    await cubit.close();
  });
}
