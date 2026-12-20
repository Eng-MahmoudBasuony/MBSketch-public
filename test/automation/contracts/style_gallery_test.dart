import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/document/domain/raster_artwork.dart';
import 'package:mbsketch/features/automation/domain/editor_edits.dart';
import 'package:mbsketch/features/automation/domain/video_storyboard.dart';
import 'package:mbsketch/features/automation/domain/video_style.dart';

import '../../../tool/mcp/style_reference.dart';
import 'desktop_session.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('public samples work without exposing the document', () async {
    final session = await DesktopSession.open(visual: false);
    final original = session.editor.state;
    final reply = await session.call('list_drawing_styles');
    final entries = reply['structuredContent']['styles'] as List;
    expect(entries, VideoStyle.values.map((s) => s.describe()).toList());
    expect(entries[5]['styleId'], 'neon');
    for (final style in VideoStyle.values) {
      final card = await session.call(
        'preview_drawing_style',
        args: {'styleId': style.name},
      );
      final image = (card['content'] as List).singleWhere(
        (item) => item['type'] == 'image',
      );
      expect(image['mimeType'], 'image/png');
      expect(
        image['data'] == base64Encode(await File(style.asset).readAsBytes()),
        true,
      );
    }
    expect(session.editor.state, same(original));
    expect(session.editor.canUndo, false);
  }, skip: !Platform.isMacOS);
  test(
    'styles preserve timing, identity and layout with optional custom ink',
    () {
      final board = DoodleProject();
      final scene = transferReference(VideoStyle.classic);
      final builder = VideoStoryboard();
      final original = builder.build(board, [scene]);
      expect(original.settings, same(board.settings));
      for (final style in VideoStyle.values) {
        final video = builder.build(board, [scene, scene], style: style);
        expect(video.settings.boardBackground, style.board);
        expect(video.scenes.first.id, board.scenes.first.id);
        final layers = video.scenes.first.graphics;
        expect(
          layers.map((g) => g.duration),
          original.scenes.first.graphics.map((g) => g.duration),
        );
        expect(layers[2].svg, contains('stroke-width="${style.width}"'));
        expect(layers[2].svg, video.scenes.last.graphics[2].svg);
        expect(layers[2].svg!.contains('Q '), style.bend > 0);
      }
    },
  );
  test('approval, reopen and undo preserve the chosen palette and reference pixels', () async {
    final source = DoodleProject();
    final session = await DesktopSession.open(
      access: EditAccess.ask,
      project: source,
    );
    final id = (await session.call(
      'get_editor_context',
    ))['structuredContent']['snapshotId'];
    Future<Map> request(String reference, {String style = 'neon'}) =>
        session.call(
          'create_video',
          args: {
            'snapshotId': id,
            'styleId': style,
            'scenes': [
              transferReference(VideoStyle.neon),
              {
                'name': 'FTP',
                'zoom': 1,
                'hold': 1,
                'layers': [
                  {
                    'kind': 'reference',
                    'value': reference,
                    'x': 0,
                    'y': 0,
                    'width': 960,
                    'height': 540,
                    'color': '#000000',
                    'seconds': 1,
                  },
                ],
              },
            ],
          },
        );
    expect((await request('../other.png'))['isError'], true);
    expect((await request('neon'))['isError'], true);
    expect(
      (await request('cartoon'))['structuredContent']['status'],
      'pending',
    );
    final review = session.grant.edits;
    expect(review.preview!.scenes, hasLength(2));
    expect(session.editor.state.project, same(source));
    review.decide(review.proposalId, true);
    final restored = DoodleProject.decode(
      session.editor.state.project.encode(),
    );
    expect(restored.settings.boardBackground, BoardBackground.dark);
    final raster = rasterArtwork(restored.scenes.last.graphics.single)!;
    expect(
      raster['png'] ==
          base64Encode(await File(VideoStyle.cartoon.asset).readAsBytes()),
      true,
    );
    session.editor.undo();
    expect(session.editor.state.project.toJson(), source.toJson());
    expect(session.editor.canUndo, false);
  }, skip: !Platform.isMacOS);
}
