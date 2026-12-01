import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/features/camera_workspace/presentation/camera_editor/camera_draft_cubit.dart';
import 'package:mbsketch/features/camera_workspace/presentation/camera_editor/camera_panel.dart';
import 'package:mbsketch/features/camera_workspace/presentation/camera_editor/camera_actions.dart';
import 'package:mbsketch/features/focus/domain/focus_effect.dart';
import 'package:mbsketch/features/design_system/presentation/widgets/timing_field.dart';

void main() {
  testWidgets(
    'camera form preserves valid legacy timing and framing without artificial ceilings',
    (tester) async {
      final original = CameraMove(
        start: 90000,
        end: 90000.004,
        fromX: 1000000,
        toY: -1000000,
        fromZoom: 1000,
        toZoom: 1000,
      );
      final scene = Scene(cameras: [original]);
      final draft = CameraDraftCubit(
        scene: scene,
        settings: const ProjectSettings(),
        sourcePlan: ScenePlan(scene, [], 90001),
        targets: [],
        original: original,
      );
      var saved = false;
      await tester.binding.setSurfaceSize(const Size(900, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 320,
              child: CameraPanel(
                draft: draft,
                onCancel: () {},
                onSave: () => saved = true,
                onDelete: () {},
                onPreview: () {},
                onCurrentView: () {},
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Advanced'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save movement'));
      await tester.pump();
      expect(saved, true);
      expect(draft.result(), same(scene));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await draft.close();
    },
  );
  testWidgets(
    'validated numeric field synchronizes external framing without dirtying its form',
    (tester) async {
      double value = 1;
      late StateSetter update;
      await tester.pumpWidget(
        MaterialApp(
          home: StatefulBuilder(
            builder: (context, setState) {
              update = setState;
              return Scaffold(
                body: Form(
                  child: TimingField(
                    label: 'Start zoom',
                    value: value,
                    min: .01,
                    max: 100,
                    onChanged: (v) => value = v,
                  ),
                ),
              );
            },
          ),
        ),
      );
      update(() => value = 2.5);
      await tester.pump();
      await tester.pump();
      expect(find.text('2.50'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.enterText(find.byType(TextFormField), '-1');
      expect(value, 2.5);
      expect(tester.state<FormState>(find.byType(Form)).validate(), isFalse);
      await tester.pump();
      expect(tester.takeException(), isNull);
    },
  );
  test('camera actions preserve unrelated data and duplicate metadata with unique identity', () {
    final first = CameraMove(
      id: 'first',
      start: 1,
      end: 3,
      sourceJson: {'Custom': 'preserved'},
    );
    final other = CameraMove(id: 'other', start: 10, end: 12);
    final scene = Scene(cameras: [first, other]);
    final copy = duplicateCamera(scene, ProjectSettings(), first);
    expect(copy.cameras.take(2), [first, other]);
    expect(copy.cameras.last.id, isNot(first.id));
    expect(copy.cameras.last.sourceJson['Custom'], 'preserved');
    expect(copy.cameras.last.start, 3);
    expect(copy.cameras.last.end, 5);
    final disabled = toggleCamera(scene, first);
    expect(disabled.cameras.first.enabled, false);
    expect(disabled.cameras.last, same(other));
    expect(
      toggleCamera(disabled, disabled.cameras.first).cameras.first.enabled,
      true,
    );
    expect(removeCamera(scene, first).cameras.single, same(other));
    expect(scene.cameras, [first, other]);
  });
  test('group focus deletion and toggle affect the complete effect only', () {
    final graphic = Graphic(
      id: 'target',
      svg: '<svg width="10" height="10"><rect width="10" height="10"/></svg>',
    );
    final base = Scene(graphics: [graphic]);
    final focus = const FocusEffect(id: 'focus', targetId: 'target', start: 1);
    final moves = focus.compile(base, ProjectSettings());
    final other = CameraMove(id: 'other', start: 20, end: 22);
    final scene = base.copyWith(cameras: [...moves, other]);
    expect(removeCamera(scene, moves.first).cameras.single, same(other));
    final changed = toggleCamera(scene, moves.first);
    expect(
      changed.cameras.where((c) => c.id != other.id).every((c) => !c.enabled),
      true,
    );
    expect(changed.graphics, scene.graphics);
    expect(changed.graphics.single, same(graphic));
    expect(changed.cameras.last, same(other));
  });
}
