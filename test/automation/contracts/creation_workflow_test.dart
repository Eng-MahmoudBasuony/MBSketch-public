import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/automation/domain/creation_workflow.dart';

import 'desktop_session.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('guided skips delegated answers and accepts corrections', () {
    Map next(Set<BriefField> known) => CreationWorkflow(
      mode: CreationMode.guided,
      materials: {StartingMaterial.idea},
      known: known,
      returning: true,
    ).next(arabic: false);
    expect(next({})['askFor'], 'topic');
    expect(next({BriefField.topic})['askFor'], 'script');
    expect(next({BriefField.topic, BriefField.script})['askFor'], 'audience');
    final ready = next(BriefField.values.toSet());
    expect(ready['stage'], 'brief_ready');
    expect(ready.containsKey('question'), false);
    expect(ready['guidance'].join(' '), contains('approval'));
  });
  test('professional requests branding and auto accepts delegated choices', () {
    Map next(CreationMode mode) => CreationWorkflow(
      mode: mode,
      materials: {StartingMaterial.video, StartingMaterial.assets},
      known: BriefField.values.toSet()..remove(BriefField.branding),
      returning: false,
    ).next(arabic: false);
    expect(next(CreationMode.professional)['askFor'], 'branding');
    expect(next(CreationMode.auto)['stage'], 'brief_ready');
    expect(next(CreationMode.auto)['greeting'], contains('Welcome'));
  });
  test(
    'metadata grant supports bilingual intake without touching a snapshot',
    () async {
      final session = await DesktopSession.open(visual: false);
      final original = session.editor.state;
      Future<Map> ask(Map args) =>
          session.call('get_creation_workflow', args: args);
      final welcome = (await ask({'locale': 'ar'}))['structuredContent'];
      expect(welcome['mode'], 'guided');
      expect(welcome['greeting'], contains('أهلًا'));
      expect(welcome['question'], contains('سكريبت'));
      final follow = (await ask({
        'locale': 'ar',
        'returning': true,
        'materials': ['script', 'recording'],
        'known': ['audience', 'language', 'platform'],
      }))['structuredContent'];
      expect(follow.containsKey('greeting'), false);
      expect(follow['remaining'], ['style']);
      expect(follow['guidance'].join(' '), contains('verbatim'));
      expect(follow['guidance'].join(' '), contains('timing reference'));
      final auto = (await ask({
        'mode': 'auto',
        'materials': ['idea'],
        'known': ['topic'],
      }))['structuredContent'];
      expect(auto['stage'], 'brief_ready');
      expect(
        (await ask({
          'known': ['topic', 'topic'],
        }))['isError'],
        true,
      );
      expect(
        (await ask({
          'materials': ['unknown'],
        }))['isError'],
        true,
      );
      expect(session.editor.state, same(original));
      expect(session.editor.canUndo, false);
    },
    skip: !Platform.isMacOS,
  );
}
