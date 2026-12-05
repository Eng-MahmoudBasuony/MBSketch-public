import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/graphic_file_export.dart';
import 'package:mbsketch/features/editor/application/editor_cubit.dart';
import 'package:mbsketch/features/image_elements/application/use_cases/selected_graphic_export.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('selected graphic delivery preserves exact SVG and document/history identity', () async {
    final artwork = ArtworkStore();
    final graphic = Graphic(name: 'source.svg', svg: '<svg>original</svg>');
    final editor = EditorCubit(
      artwork,
      project: DoodleProject(
        scenes: [
          Scene(graphics: [graphic]),
        ],
      ),
    );
    addTearDown(() async {
      await editor.close();
      await artwork.dispose();
    });
    editor.select(graphic.id);
    final before = editor.state;
    GraphicFile? delivered;
    final operation = SelectedGraphicExportOperation(
      editor,
      artwork,
      save: (file) async {
        delivered = file;
        return Uri.parse('file:///saved.svg');
      },
    );
    expect(
      await operation.run(isOpen: () => true),
      SelectedGraphicExportResult.saved,
    );
    expect(utf8.decode(delivered!.bytes), graphic.svg);
    expect(editor.state, same(before));
    expect(operation.isRunning, false);
  });
  test('duplicate export is suppressed and closing the view prevents native delivery', () async {
    final artwork = ArtworkStore();
    final graphic = Graphic(svg: '<svg/>');
    final editor = EditorCubit(
      artwork,
      project: DoodleProject(
        scenes: [
          Scene(graphics: [graphic]),
        ],
      ),
    );
    addTearDown(() async {
      await editor.close();
      await artwork.dispose();
    });
    editor.select(graphic.id);
    final preparing = Completer<GraphicFile>();
    var open = true;
    var deliveries = 0;
    final operation = SelectedGraphicExportOperation(
      editor,
      artwork,
      prepare: (_, _) => preparing.future,
      save: (_) async {
        deliveries++;
        return Uri.parse('file:///saved.svg');
      },
    );
    final first = operation.run(isOpen: () => open);
    expect(
      await operation.run(isOpen: () => open),
      SelectedGraphicExportResult.inProgress,
    );
    open = false;
    preparing.complete(await graphicFile(graphic, artwork));
    expect(await first, SelectedGraphicExportResult.discarded);
    expect(deliveries, 0);
    expect(operation.isRunning, false);
  });
}
