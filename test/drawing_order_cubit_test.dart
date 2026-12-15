import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/drawing_order/presentation/order_editor/drawing_order_cubit.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ArtworkStore art;
  late EditorCubit editor;
  late DrawingOrderCubit draft;
  setUp(() {
    art = ArtworkStore();
    editor = EditorCubit(
      art,
      project: DoodleProject(
        scenes: [
          Scene(
            id: 'first',
            graphics: [
              Graphic(id: 'a'),
              Graphic(id: 'b'),
              Graphic(id: 'c'),
            ],
          ),
          Scene(id: 'second'),
        ],
      ),
    );
    draft = DrawingOrderCubit(editor);
  });
  tearDown(() async {
    await draft.close();
    await editor.close();
    await art.dispose();
  });
  test(
    'canvas clicks advance through overlap without mutating the document',
    () {
      editor.load(
        DoodleProject(
          scenes: [
            Scene(
              id: 'overlap',
              graphics: [
                Graphic(id: 'label', x: 20, y: 30, width: 40, height: 20),
                Graphic(id: 'connector', x: 10, y: 10, width: 70, height: 80),
              ],
            ),
          ],
        ),
      );
      final project = editor.state.project;
      draft.begin(DrawingOrderScope.scene);
      draft.chooseAt(const Offset(40, 40));
      expect(draft.state.choices, ['connector']);
      draft.chooseAt(const Offset(40, 40));
      expect(draft.state.choices, ['connector', 'label']);
      expect(draft.state.remainingCount, 0);
      draft.chooseAt(const Offset(40, 40));
      expect(draft.state.choices, ['connector', 'label']);
      draft.undoChoice();
      expect(draft.state.remainingIds, {'label'});
      draft.chooseAt(const Offset(40, 40));
      expect(draft.state.choices, ['connector', 'label']);
      expect(editor.state.project, same(project));
      expect(editor.canUndo, false);
      draft.cancel();
      expect(editor.state.project, same(project));
    },
  );

  test('canvas choice skips ineligible and hidden graphics and whole chosen groups', () {
    editor.load(
      DoodleProject(
        scenes: [
          Scene(
            id: 'overlap',
            graphics: [
              Graphic(id: 'label', x: 0, y: 0, width: 100, height: 100),
              Graphic(
                id: 'group-a',
                x: 0,
                y: 0,
                width: 100,
                height: 100,
                groupId: 'pair',
              ),
              Graphic(
                id: 'group-b',
                x: 0,
                y: 0,
                width: 100,
                height: 100,
                groupId: 'pair',
                locked: true,
              ),
              Graphic(
                id: 'hidden',
                x: 0,
                y: 0,
                width: 100,
                height: 100,
                visible: false,
              ),
              Graphic(
                id: 'outside-selection',
                x: 0,
                y: 0,
                width: 100,
                height: 100,
              ),
            ],
          ),
        ],
      ),
    );
    editor.select('label');
    draft.begin(DrawingOrderScope.selection);
    draft.chooseAt(const Offset(50, 50));
    expect(draft.state.choices, ['label']);
    draft.begin(DrawingOrderScope.scene);
    draft.choose('outside-selection');
    draft.chooseAt(const Offset(50, 50));
    expect(draft.state.choices, ['outside-selection', 'group-b']);
    expect(draft.state.remainingIds, {'label'});
    draft.chooseAt(const Offset(50, 50));
    expect(draft.state.choices, ['outside-selection', 'group-b', 'label']);
    draft.reset();
    expect(draft.state.remainingCount, 4);
  });

  test(
    'canvas choice respects rotated bounds and invalidates stale scene drafts',
    () {
      editor.load(
        DoodleProject(
          scenes: [
            Scene(
              id: 'rotation',
              graphics: [
                Graphic(
                  id: 'rotated',
                  x: 0,
                  y: 0,
                  width: 100,
                  height: 20,
                  rotation: math.pi / 2,
                ),
              ],
            ),
            Scene(id: 'other'),
          ],
        ),
      );
      draft.begin(DrawingOrderScope.scene);
      draft.chooseAt(const Offset(5, 10));
      expect(draft.state.choices, isEmpty);
      draft.chooseAt(const Offset(50, 45));
      expect(draft.state.choices, ['rotated']);
      editor.load(
        DoodleProject(
          scenes: [
            Scene(
              id: 'changed',
              graphics: [Graphic(id: 'new')],
            ),
          ],
        ),
      );
      draft.chooseAt(const Offset(50, 45));
      expect(draft.state.stale, true);
      expect(draft.state.choices, ['rotated']);
    },
  );
  test(
    'click/undo/reset/cancel owns only immutable draft, never document history',
    () {
      final original = editor.state.project;
      draft.begin(DrawingOrderScope.scene);
      draft.choose('c');
      draft.choose('c');
      draft.choose('missing');
      expect(draft.state.choices, ['c']);
      expect(draft.state.resultIds, ['c', 'a', 'b']);
      expect(draft.state.remainingCount, 2);
      draft.choose('b');
      expect(draft.state.resultIds, ['c', 'b', 'a']);
      draft.undoChoice();
      expect(draft.state.choices, ['c']);
      draft.setPreviewing(true);
      expect(draft.state.previewing, isTrue);
      draft.reset();
      expect(draft.state.resultIds, ['a', 'b', 'c']);
      expect(draft.state.previewing, isFalse);
      expect(identical(editor.state.project, original), isTrue);
      expect(editor.canUndo, isFalse);
      expect(editor.state.plan, isNull);
      draft.cancel();
      expect(draft.state.active, isFalse);
    },
  );
  test(
    'synchronous validation rejects changed scene before stream delivery',
    () {
      draft.begin(DrawingOrderScope.scene);
      draft.choose('c');
      editor.selectScene(1);
      draft.choose('a');
      expect(draft.state.stale, isTrue);
      expect(draft.state.active, isFalse);
      expect(draft.state.choices, ['c']);
    },
  );
  test(
    'identical reload invalidates epoch even with matching scene and order',
    () {
      draft.begin(DrawingOrderScope.scene);
      final project = editor.state.project;
      editor.load(project);
      expect(draft.validate(), isFalse);
      expect(draft.state.stale, isTrue);
    },
  );
  test(
    'content changes stay valid; order and eligibility changes stale draft',
    () async {
      await editor.rebuild();
      draft.begin(DrawingOrderScope.scene);
      draft.choose('c');
      editor.updateGraphic(
        editor.state.scene.graphics.first.copyWith(x: 12, duration: 7),
      );
      expect(draft.validate(), isTrue);
      await editor.stream.firstWhere((s) => !s.busy);
      editor.reorderGraphic(0, 1);
      expect(draft.validate(), isFalse);
      await editor.stream.firstWhere((s) => !s.busy);
      draft.begin(DrawingOrderScope.scene);
      editor.updateGraphic(
        editor.state.scene.graphics.first.copyWith(visible: false),
      );
      expect(draft.validate(), isFalse);
      await editor.stream.firstWhere((s) => !s.busy);
    },
  );

  test('selection changes do not alter captured selected-only slots', () {
    editor.select('a');
    draft.begin(DrawingOrderScope.selection);
    editor.select('b');
    expect(draft.validate(), isTrue);
    draft.choose('b');
    expect(draft.state.choices, isEmpty);
    draft.choose('a');
    expect(draft.state.choices, ['a']);
  });
}
