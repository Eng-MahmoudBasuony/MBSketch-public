import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/features/timeline_view/presentation/timeline/timeline_view_cubit.dart';
import 'package:mbsketch/features/timeline_view/presentation/timeline/widgets/timeline_strip.dart';

void main() {
  for (final accurate in [false, true]) {
    testWidgets(
      'clicking second recording dispatches its identity in timeline accurate=$accurate',
      (tester) async {
        final scene = Scene(
          graphics: [Graphic(text: "Narration scene", duration: 4)],
          audioClips: [
            for (var i = 0; i < 2; i++)
              SceneAudioClip(
                id: 'c$i',
                clip: AudioClip(name: 'part$i.wav', data: 'AQID'),
                start: i * 2,
                sourceDuration: 2,
              ),
          ],
        );
        final project = DoodleProject(scenes: [scene]);
        final plan = ProjectPlan(project, [
          SceneSegment(ScenePlan(scene, [], 4), 0, 0, Transition.none),
        ], 4);
        final view = TimelineViewCubit()..configure(4);
        addTearDown(view.close);
        (int, String)? clicked;
        var legacyCalls = 0;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SizedBox(
                height: 300,
                child: TimelineStrip(
                  project: project,
                  plan: plan,
                  renderer: DoodleRenderer(ArtworkStore()),
                  zoom: 1,
                  view: accurate ? view : null,
                  selected: 0,
                  onSelect: (_) {},
                  onMenu: (_, _) {},
                  onCamera: (_, _) {},
                  onAudio: (_) {
                    legacyCalls++;
                  },
                  onAudioClip: (i, id) {
                    clicked = (i, id);
                  },
                  onMusic: () {},
                  onAdd: () {},
                  onReorder: (_, _) {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('part1.wav').first);
        await tester.pump();
        expect(clicked, (0, 'c1'));
        expect(legacyCalls, 0);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
