import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/script_studio/script_studio_feature.dart';

import 'script_studio_test.dart' show FakeStudioAi, MemoryStudioRepository;

class UnavailableAccountEvents extends FakeStudioAi {
  int closes = 0;
  @override
  Stream<bool> get accountChanges =>
      throw StateError('subscription unavailable');
  @override
  Future<void> close() async {
    closes++;
    await super.close();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('failed Cubit construction releases acquired AI without taking borrowed artwork ownership', () async {
    final ai = UnavailableAccountEvents();
    final artwork = ArtworkStore();
    addTearDown(artwork.dispose);
    await expectLater(
      createScriptStudioSession(
        DoodleProject(),
        artwork,
        repositoryFactory: () async => MemoryStudioRepository(),
        aiFactory: () async => ai,
      ),
      throwsStateError,
    );
    expect(ai.closes, 1);
    expect(ai.accountEvents.isClosed, true);
  });
}
