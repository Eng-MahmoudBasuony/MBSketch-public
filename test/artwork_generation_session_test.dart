import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/generation/contracts/reference_image_ai.dart';
import 'package:mbsketch/core/generation/contracts/studio_ai.dart';
import 'package:mbsketch/features/reference_studio/domain/sessions/artwork_generation_session.dart';

class _Planner extends Fake implements StudioAi {
  int closed = 0;
  @override
  Future<StudioConnection> connect() async => const StudioConnection(
    signedIn: true,
    model: 'default',
    models: ['default', 'saved'],
  );
  @override
  Future<void> close() async {
    closed++;
  }
}

class _Images extends Fake implements ReferenceImageAi {
  int closed = 0;
  bool failClose = false;
  @override
  Future<void> close() async {
    closed++;
    if (failClose) throw StateError('image close failed');
  }
}

void main() {
  test(
    'completion releases planner before images and uses available saved model',
    () async {
      final planner = _Planner(), images = _Images();
      final session = await ArtworkGenerationSession.open(
        openPlanner: () async => planner,
        readPreferredModel: () async => 'saved',
        openImages: () async {
          expect(planner.closed, 1);
          return images;
        },
        retainPlanner: false,
      );
      expect(session.model, 'saved');
      expect(session.planner, isNull);
      await session.close();
      await session.close();
      expect(planner.closed, 1);
      expect(images.closed, 1);
    },
  );
  for (final failPreferences in [true, false]) {
    test(
      'partial ${failPreferences ? 'preferences' : 'images'} acquisition failure releases planner',
      () async {
        final planner = _Planner();
        await expectLater(
          ArtworkGenerationSession.open(
            openPlanner: () async => planner,
            readPreferredModel: () async {
              if (failPreferences) throw StateError('preferences');
              return 'missing';
            },
            openImages: () async => throw StateError('images'),
            retainPlanner: true,
          ),
          throwsStateError,
        );
        expect(planner.closed, 1);
      },
    );
  }
  test('separation retains planner, falls back model, and attempts all cleanup once', () async {
    final planner = _Planner(), images = _Images()..failClose = true;
    final session = await ArtworkGenerationSession.open(
      openPlanner: () async => planner,
      readPreferredModel: () async => 'missing',
      openImages: () async => images,
      retainPlanner: true,
    );
    expect(session.model, 'default');
    expect(session.planner, same(planner));
    expect(planner.closed, 0);
    await expectLater(session.close(), throwsStateError);
    await expectLater(session.close(), throwsStateError);
    expect(images.closed, 1);
    expect(planner.closed, 1);
  });
}
