import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/automation/domain/editor_edits.dart';

import 'desktop_session.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late DesktopSession session;
  late DoodleProject original;
  late Map target;

  Future<Map> invoke(String name, [Map args = const {}]) async {
    final result = await session.call(name, args: args);
    expect(
      result['isError'],
      isNot(true),
      reason: '$name ${result['content']}',
    );
    if (name == 'render_frame' || name == 'preview_drawing') {
      final image = result['content'].singleWhere(
        (item) => item['type'] == 'image',
      );
      expect(image['mimeType'], 'image/png');
      expect(base64Decode(image['data']).take(8), [
        137,
        80,
        78,
        71,
        13,
        10,
        26,
        10,
      ]);
    }
    return result['structuredContent'] as Map;
  }

  Future<Map> open(EditAccess access) async {
    final file = File('docs/examples/flutter-pub-get/flutter-pub-get.mbsketch');
    original = DoodleProject.decode(await file.readAsString());
    session = await DesktopSession.open(access: access, project: original);
    final context = await invoke('get_editor_context');
    final graphic = session.editor.state.scene.graphics.singleWhere(
      (g) => g.name == 'Manifest illustration',
    );
    target = {'snapshotId': context['snapshotId'], 'graphicId': graphic.id};
    return context;
  }

  void expectOriginal() {
    expect(session.editor.state.project.toJson(), original.toJson());
    expect(session.editor.canUndo, false);
  }

  test(
    'read tools return scene data, strokes and PNGs without edits',
    () async {
      final context = await open(EditAccess.readOnly);
      final snapshot = {'snapshotId': context['snapshotId']};
      final scene = await invoke('get_scene', {
        ...snapshot,
        'sceneId': context['activeSceneId'],
      });
      expect(
        scene['graphics'].map((g) => g['id']),
        contains(target['graphicId']),
      );
      final frame = await invoke('render_frame', {
        ...snapshot,
        'timeSeconds': 0,
        'maxEdgePx': 128,
      });
      expect(frame['width'], 128);
      final style = await invoke('get_drawing_style', target);
      expect(style['presets'], contains('petrol'));
      final strokes = await invoke('get_strokes', target);
      final check = await invoke('validate_drawing', target);
      expect(check['suggestedOrder'], hasLength(strokes['strokes'].length));
      final preview = await invoke('preview_drawing', {
        ...target,
        'progress': .5,
      });
      expect(preview['progress'], .5);
      expectOriginal();
    },
    skip: !Platform.isMacOS,
  );

  final edits = <String, Map>{
    'set_graphic_duration': {'durationSeconds': 2.125},
    'set_drawing_style': {'style': 'petrol', 'optimize': true},
    'set_pen_style': {'color': '#123456', 'width': 3},
    'set_hand_style': {'hand': 4},
    'reverse_stroke': {'strokeId': 1},
    'reorder_strokes': {},
    'optimize_strokes': {},
  };
  for (final access in [EditAccess.ask, EditAccess.full]) {
    for (final entry in edits.entries) {
      test(
        '${access.name} ${entry.key} respects approval and history',
        () async {
          await open(access);
          final args = {...target, ...entry.value};
          if (entry.key == 'reorder_strokes') {
            final info = await invoke('get_strokes', target);
            args['order'] = (info['strokes'] as List).reversed
                .map((s) => s['id'])
                .toList();
          }
          final result = await invoke(entry.key, args);
          final id = result['proposalId'] as String;
          expect(result['graphicId'], target['graphicId']);
          if (access == EditAccess.ask) {
            expect(result['status'], 'pending');
            expectOriginal();
            session.grant.edits.decide(id, false);
          } else {
            expect(result['status'], 'applied');
            expect(session.editor.canUndo, true);
            expect(
              session.editor.state.project.toJson(),
              isNot(original.toJson()),
            );
          }
          final status = await invoke('get_edit_status', {'proposalId': id});
          expect(
            status['status'],
            access == EditAccess.ask ? 'rejected' : 'applied',
          );
          if (access == EditAccess.full) session.editor.undo();
          expectOriginal();
        },
        skip: !Platform.isMacOS,
      );
    }
  }
}
