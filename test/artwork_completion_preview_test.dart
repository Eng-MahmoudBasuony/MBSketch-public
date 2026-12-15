import 'support/async_test_driver.dart';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/reference_studio/presentation/artwork_completion/artwork_completion_preview.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/features/reference_studio/presentation/artwork_completion/artwork_completion_cubit.dart';
import 'package:mbsketch/features/segment_preview/presentation/preview_range/widgets/project_plan_preview.dart';

import 'artwork_completion_test.dart' as helpers;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('scene review uses prepared artwork without approval, history or unrelated scene builds; stale review is rejected', () async {
    final bytes = await helpers.png();
    final source = DoodleProject(
      scenes: [
        Scene(id: 's', graphics: [helpers.reference('a', bytes)]),
        Scene(id: 'other'),
      ],
    );
    final editor = EditorCubit(ArtworkStore(), project: source);
    final draft = ArtworkCompletionCubit(
      images: helpers.Images(await helpers.png(completed: true)),
      vectorizer: helpers.Tracer(),
      model: 'm',
    );
    addTearDown(() async {
      await draft.close();
      await editor.close();
      await editor.artworks.dispose();
    });
    await draft.load(source.scenes.first.graphics);
    draft.setRegion(0, const Rect.fromLTWH(.5, .5, .5, .5));
    await draft.generate(0, 'Complete corner');
    final plan = await buildArtworkCompletionPreview(
      editor,
      draft,
      source: source,
      documentEpoch: 0,
      revision: 0,
      sceneId: 's',
    );
    expect(plan.project.scenes.length, 1);
    expect(
      plan.project.scenes.single.graphics.single.svg,
      draft.state.items.single.svg,
    );
    expect(identical(editor.state.project, source), true);
    expect(editor.canUndo, false);
    expect(draft.approvedArtwork(), isEmpty);
    editor.selectScene(1);
    await expectLater(
      buildArtworkCompletionPreview(
        editor,
        draft,
        source: source,
        documentEpoch: 0,
        revision: 0,
        sceneId: 's',
      ),
      throwsA(isA<PlanBuildCancelled>()),
    );
  });
  testWidgets(
    'shared plan viewer plays, seeks and resets on a new plan without owning its store',
    (tester) async {
      final store = ArtworkStore();
      final plan = await tester.runAsync(
        () => ProjectPlan.build(
          DoodleProject(
            settings: const ProjectSettings(showBrand: false),
            scenes: [Scene(holdDuration: 2)],
          ),
          store,
        ),
      );
      final first = Future.value(plan!), second = Future.value(plan);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ProjectPlanPreview(plan: first, artworks: store),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.widget<Slider>(find.byType(Slider)).value, 1);
      await tester.tap(find.byIcon(Icons.play_arrow));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byIcon(Icons.pause), findsOneWidget);
      expect(tester.widget<Slider>(find.byType(Slider)).value, lessThan(1));
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ProjectPlanPreview(plan: second, artworks: store),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.widget<Slider>(find.byType(Slider)).value, 1);
      await tester.pumpWidget(const SizedBox());
      final artwork = await tester.runAsync(
        () => store.load(
          Graphic(
            svg: '<svg xmlns="http://www.w3.org/2000/svg" width="10" height="10"><path d="M0 0h10v10h-10Z"/></svg>',
          ),
        ),
      );
      expect(artwork!.size, const Size(10, 10));
      await disposeWidgetFixture(tester, store.dispose);
    },
  );
}
