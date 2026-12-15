import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/generation/contracts/studio_ai.dart';
import 'package:mbsketch/features/reference_studio/domain/use_cases/generation/resolve_generation_model.dart';

class _Planner extends Fake implements StudioAi {
  _Planner(this.connection);
  final StudioConnection connection;
  int calls = 0;

  @override
  Future<StudioConnection> connect() async {
    calls++;
    return connection;
  }
}

void main() {
  test(
    'picker and checkpoint take priority without an account request',
    () async {
      final planner = _Planner(const StudioConnection());
      Future<String> resolve(String selected) => resolveGenerationModel(
        planner: planner,
        selected: selected,
        fallback: 'checkpoint',
      );
      expect(await resolve('picker'), 'picker');
      expect(await resolve(' '), 'checkpoint');
      expect(planner.calls, 0);
    },
  );

  test('only an available signed-in model can start a fresh draft', () async {
    Future<String> resolve({required bool signedIn, required String model}) =>
        resolveGenerationModel(
          planner: _Planner(
            StudioConnection(
              signedIn: signedIn,
              model: model,
              models: const ['offered'],
            ),
          ),
          selected: '',
        );
    expect(await resolve(signedIn: true, model: 'offered'), 'offered');
    for (final (signedIn, model) in [
      (true, 'missing'),
      (false, 'offered'),
      (true, ''),
    ]) {
      await expectLater(
        resolve(signedIn: signedIn, model: model),
        throwsA(isA<ReferenceModelUnavailable>()),
      );
    }
  });
}
