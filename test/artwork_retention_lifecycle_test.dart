import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/document/domain/raster_artwork.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/renderer.dart';

// Current-policy characterization, not a requirement to retain unused entries
// forever. A future evidenced policy may revise identity expectations explicitly.
const svg =
    '<svg width="80" height="40"><path d="M0 0L80 40" '
    'stroke="blue" fill="none"/></svg>';
Graphic vector(String id) => Graphic(id: id, svg: svg, width: 80, height: 40);
DoodleProject project(String id, List<Graphic> graphics) => DoodleProject(
  id: id,
  scenes: [Scene(graphics: graphics)],
);
Future<void> ready(EditorCubit editor) async {
  if (!editor.state.busy && editor.state.plan != null) return;
  await editor.stream
      .firstWhere((s) => !s.busy && s.plan != null)
      .timeout(const Duration(seconds: 20));
  expect(editor.state.error, isNull);
}

Future<ui.Image> image() async {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawColor(const ui.Color(0xff123456), ui.BlendMode.src);
  final picture = recorder.endRecording();
  try {
    return await picture.toImage(16, 16);
  } finally {
    picture.dispose();
  }
}

Graphic raster(String id, [List<double>? crop]) {
  // Minimal PNG header for the injected decoder's dimension check.
  final bytes = Uint8List(24)..setAll(0, [137, 80, 78, 71]);
  ByteData.sublistView(bytes)
    ..setUint32(16, 16)
    ..setUint32(20, 16);
  return Graphic(
    id: id,
    sourceJson: {
      rasterArtworkKey: {'bytes': base64Encode(bytes), 'crop': ?crop},
    },
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'same content reuses artwork across different project and graphic IDs',
    () async {
      final store = ArtworkStore();
      final editor = EditorCubit(store);
      try {
        editor.load(project('first', [vector('first-g')]));
        await ready(editor);
        final first =
            editor.state.plan!.segments.single.plan.graphics.single.artwork;
        editor.load(project('second', [vector('second-g')]));
        await ready(editor);
        expect(
          editor.state.plan!.segments.single.plan.graphics.single.artwork,
          same(first),
        );
        expect(await store.load(vector('third-g')), same(first));
      } finally {
        await editor.close();
        await store.dispose();
      }
    },
  );
  test(
    'load clears history but preserves copied source for cross-project paste',
    () async {
      final store = ArtworkStore();
      final editor = EditorCubit(store);
      try {
        editor.load(project('first', [vector('g')]));
        await ready(editor);
        editor.select('g');
        editor.copy();
        editor.deleteSelection();
        await ready(editor);
        expect(editor.canUndo, isTrue);
        editor.undo();
        await ready(editor);
        expect(editor.canRedo, isTrue);
        editor.load(project('second', []));
        await ready(editor);
        expect(editor.canUndo, isFalse);
        expect(editor.canRedo, isFalse);
        expect(editor.canPaste, isTrue);
        editor.paste();
        await ready(editor);
        expect(editor.state.scene.graphics.single.svg, svg);
        editor.undo();
        await ready(editor);
        expect(editor.state.scene.graphics, isEmpty);
        editor.redo();
        await ready(editor);
        expect(editor.state.scene.graphics.single.svg, svg);
      } finally {
        await editor.close();
        await store.dispose();
      }
    },
  );
  test(
    'raster crops have separate pictures but share one decoded source',
    () async {
      var decodes = 0;
      final store = ArtworkStore(
        rasterDecoder: (_) {
          decodes++;
          return image();
        },
      );
      try {
        final first = await store.load(raster('full'));
        final cropped = await store.load(raster('crop', [0, 0, .5, 1]));
        expect(first, isNot(same(cropped)));
        expect(decodes, 1);
        expect(first.size.width, 16);
        expect(cropped.size.width, 8);
      } finally {
        await store.dispose();
      }
    },
  );
  test(
    'superseded pending build finishes cached work without restoring old plan',
    () async {
      final decoded = Completer<ui.Image>();
      var decodes = 0;
      final store = ArtworkStore(
        rasterDecoder: (_) {
          decodes++;
          return decoded.future;
        },
      );
      final editor = EditorCubit(store);
      try {
        final old = raster('pending');
        editor.load(project('old', [old]));
        await Future<void>.delayed(Duration.zero);
        expect(decodes, 1);
        editor.load(project('new', [vector('new')]));
        await ready(editor);
        decoded.complete(await image());
        final retained = await store.load(old);
        await Future<void>.delayed(Duration.zero);
        expect(editor.state.project.id, 'new');
        expect(editor.state.plan!.project.id, 'new');
        expect(retained.isRaster, isTrue);
        expect(decodes, 1);
      } finally {
        await editor.close();
        await store.dispose();
      }
    },
  );
  test(
    'borrowed old plan remains renderable until its store is disposed',
    () async {
      final store = ArtworkStore();
      final editor = EditorCubit(store);
      try {
        editor.load(project('old', [vector('g')]));
        await ready(editor);
        final borrowed = editor.state.plan!;
        editor.load(project('new', []));
        await ready(editor);
        final frame = await DoodleRenderer(store)
            .frame(borrowed, borrowed.duration, scale: .2, hideHand: true);
        expect(frame.width, greaterThan(0));
        frame.dispose();
        expect(
          borrowed
              .segments
              .single
              .plan
              .graphics
              .single
              .artwork
              .picture
              .debugDisposed,
          isFalse,
        );
      } finally {
        await editor.close();
        await store.dispose();
      }
    },
  );
  test(
    'disposal waits for pending decode and closes future loads idempotently',
    () async {
      final decoded = Completer<ui.Image>();
      final store = ArtworkStore(rasterDecoder: (_) => decoded.future);
      final pending = store.load(raster('pending'));
      final disposal = store.dispose();
      var done = false;
      disposal.then((_) => done = true);
      await Future<void>.delayed(Duration.zero);
      expect(done, isFalse);
      decoded.complete(await image());
      final artwork = await pending;
      await disposal;
      expect(artwork.picture.debugDisposed, isTrue);
      expect(identical(store.dispose(), disposal), isTrue);
      await expectLater(store.load(vector('closed')), throwsStateError);
    },
  );
}
