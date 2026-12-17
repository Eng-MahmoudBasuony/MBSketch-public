import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/stroke_route.dart';
import 'package:mbsketch/features/automation/domain/editor_edits.dart';
import 'package:mbsketch/features/automation/domain/editor_grant.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ArtworkStore store;
  late EditorCubit editor;
  late EditorGrant grant;
  late String snapshot, id;
  late DoodleProject original;
  Future<void> open(EditAccess access, {DoodleProject? project}) async {
    store = ArtworkStore();
    original =
        project ??
        DoodleProject.decode(
          await File('docs/examples/flutter-pub-get/flutter-pub-get.mbsketch')
              .readAsString(),
        );
    editor = EditorCubit(store, project: original);
    grant = EditorGrant(editor, visual: true, access: access, onReview: (_) {});
    addTearDown(() async {
      grant.revoke();
      await editor.close();
      store.dispose();
    });
    await editor.rebuild();
    id = project == null
        ? editor.state.scene.graphics[3].id
        : editor.state.scene.graphics.first.id;
    snapshot = grant.read()['snapshotId'];
  }

  Future<Map> edit(String tool, [Map<String, dynamic> args = const {}]) async =>
      grant.changeDrawing(snapshot, id, tool, args, cancelled: () => false);
  Future<List<int>> pixels(double progress, [String? proposal]) async =>
      (await grant.drawingFrame(
        snapshot,
        id,
        progress,
        proposal,
        cancelled: () => false,
      )).frame.png;
  test('sample routes reduce pen travel, preserve settled pixels and survive reopening', () async {
    await open(EditAccess.ask);
    final info = grant.inspectDrawing(snapshot, id, 'get_strokes');
    expect(info['routeSupported'], true);
    final settled = await pixels(1);
    final mid = await pixels(.5);
    final reply = await edit('optimize_strokes');
    expect(reply['status'], 'pending');
    expect(reply['afterTravel'], lessThan(reply['beforeTravel']));
    final proposal = reply['proposalId'];
    expect(await pixels(1, proposal), settled);
    expect(await pixels(.5, proposal), isNot(mid));
    expect(editor.canUndo, false);
    grant.edits.decide(proposal, true);
    final restored = DoodleProject.decode(
      jsonEncode(editor.state.project.toJson()),
    );
    final strokes = (await store.load(restored.scenes.first.graphics[3]))
        .penStrokes;
    expect(strokes.map((s) => s.id).toList(), reply['order']);
    expect(penTravel(strokes), closeTo(reply['afterTravel'], .01));
    editor.undo();
    expect(editor.state.project.toJson(), original.toJson());
  });
  test('style + travel form one review and remain reversible', () async {
    await open(EditAccess.ask);
    final result = await edit('set_drawing_style', {
      'style': 'petrol',
      'optimize': true,
    });
    expect(result['status'], 'pending');
    expect(await pixels(1, result['proposalId']), isNot(await pixels(1)));
    expect(result['projectAfterSeconds'], result['projectBeforeSeconds']);
    grant.edits.decide(result['proposalId'], true);
    final layer = editor.state.scene.graphics[3];
    expect(layer.svg, contains('stroke="#087f84"'));
    expect(layer.svg, contains('fill="#bdd9f2"'));
    expect(layer.id, id);
    editor.undo();
    expect(editor.canUndo, false);
    expect(editor.state.project.toJson(), original.toJson());
  });
  test('read only cannot write, text stays untouched', () async {
    await open(EditAccess.readOnly);
    expect(
      grant.inspectDrawing(
        snapshot,
        editor.state.scene.graphics.first.id,
        'validate_drawing',
      )['routeSupported'],
      false,
    );
    await expectLater(
      edit('set_hand_style', {'hand': 4}),
      throwsA(isA<EditFailure>()),
    );
    expect(editor.canUndo, false);
  });
  test('bad orders, widths, colors and hands cannot create history', () async {
    await open(EditAccess.full);
    expect(readStrokeRoute('1,-1', 2), isNull);
    await expectLater(
      edit('reorder_strokes', {
        'order': [1, -1],
      }),
      throwsA(isA<EditFailure>()),
    );
    await expectLater(
      edit('set_pen_style', {'color': 'url(x)', 'width': 2}),
      throwsA(isA<EditFailure>()),
    );
    await expectLater(
      edit('set_hand_style', {'hand': 5}),
      throwsA(isA<EditFailure>()),
    );
    expect(editor.canUndo, false);
    expect((await edit('set_hand_style', {'hand': 4}))['status'], 'applied');
    expect(editor.state.project.settings.hand, 4);
    editor.undo();
    expect(editor.state.project.settings.hand, original.settings.hand);
  });
  test(
    'centerline reversal starts from opposite end and retains complete image',
    () async {
      await open(
        EditAccess.ask,
        project: DoodleProject(
          scenes: [
            Scene(
              graphics: [
                Graphic(
                  svg: '<svg xmlns="http://www.w3.org/2000/svg" width="100" height="30" data-mbsketch-reveal="centerline"><path d="M5 5 L95 25" fill="none" stroke="#002244" stroke-width="3" stroke-linecap="round"/></svg>',
                ),
              ],
            ),
          ],
        ),
      );
      final proposal = (await edit('reverse_stroke', {
        'strokeId': 1,
      }))['proposalId'];
      expect(await pixels(.35, proposal), isNot(await pixels(.35)));
      expect(await pixels(1, proposal), await pixels(1));
      grant.edits.decide(proposal, false);
      expect(editor.canUndo, false);
    },
  );
}
