import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/automation/domain/brand_style.dart';
import 'package:mbsketch/features/automation/domain/editor_edits.dart';
import 'package:mbsketch/features/automation/domain/editor_grant.dart';
import 'package:mbsketch/features/automation/domain/video_style.dart';
import 'package:mbsketch/features/design_profiles/domain/project_design_profiles.dart';

import '../../../tool/mcp/style_reference.dart';
import 'desktop_session.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('staged brand survives review and reopening as one portable profile', () async {
    final source = DoodleProject();
    final session = await DesktopSession.open(
      access: EditAccess.ask,
      project: source,
    );
    Future<Map> upload(int offset, String chunk, bool last) => session.call(
      'stage_style_image',
      args: {'offset': offset, 'chunk': chunk, 'last': last},
    );
    expect((await upload(1, 'AAAA', false))['isError'], true);
    expect((await upload(0, 'AAAA', true))['isError'], true);
    const pixel =
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=';
    final partial = await upload(0, pixel.substring(0, 16), false);
    expect(partial['structuredContent']['nextOffset'], 12);
    final done = await upload(12, pixel.substring(16), true);
    final id = done['structuredContent']['imageId'];
    final images = session.grant.styleImages;
    expect(images.lookup(id).digest, id);
    final context = await session.call('get_editor_context');
    final brand = {
      'name': 'Midnight',
      'direction': 'Warm file highlights',
      'palette': ['#ABCDEF', '#FF9933'],
      'references': [id],
      'strokeWidth': 3.2,
    };
    Future<Map> create(Map overrides) => session.call(
      'create_video',
      args: {
        'snapshotId': context['structuredContent']['snapshotId'],
        'styleId': 'neon',
        'brand': {...brand, ...overrides},
        'scenes': [
          transferReference(VideoStyle.neon),
          transferReference(VideoStyle.neon),
        ],
      },
    );
    for (final invalid in [
      {
        'palette': ['red'],
      },
      {'strokeWidth': 0},
      {
        'references': ['../image'],
      },
      {
        'references': [id, id],
      },
    ]) {
      expect((await create(invalid))['isError'], true);
    }
    expect((await create({}))['structuredContent']['status'], 'pending');
    expect(session.editor.canUndo, false);
    final review = session.grant.edits;
    review.decide(review.proposalId, true);
    final project = DoodleProject.decode(session.editor.state.project.encode());
    expect(project.settings.strokeWidth, 3.2);
    expect(project.settings.boardBackground, BoardBackground.dark);
    expect((project.sourceJson[projectDesignProfilesKey] as Map).length, 1);
    for (final scene in project.scenes) {
      expect(scene.graphics.first.color, 0xffabcdef);
      expect(BrandStyle.read(project, scene)!.description, {
        'styleId': 'neon',
        ...brand,
      });
    }
    session.editor.undo();
    expect(session.editor.state.project.toJson(), source.toJson());
    session.grant.revoke();
    expect(() => images.lookup(id), throwsA(isA<EditFailure>()));
  }, skip: !Platform.isMacOS);
}
