import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:mbsketch/features/text_editing/presentation/text_editor/text_editor_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/text_editing/presentation/text_editor/formatted_text_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'selection formatting preserves outside characters and whole-text defaults',
    () {
      final controller = FormattedTextController(Graphic(text: 'ABCD'));
      controller.selection = const TextSelection(
        baseOffset: 1,
        extentOffset: 3,
      );
      controller.apply('bold', true);
      expect(controller.bold, false);
      final runs = resolveTextRuns(controller.text, controller.runs);
      expect(runs.first.bold, false);
      expect(runs[1].bold, true);
      expect(runs.last.bold, false);
      controller.selection = const TextSelection.collapsed(offset: 4);
      controller.apply('italic', true);
      expect(controller.italic, true);
      controller.dispose();
    },
  );
  // Advance the debounce and future completions independently of host load.
  const previewWindow = Duration(seconds: 1);
  test('latest text wins when an older preview finishes later', () {
    fakeAsync((time) {
      final first = Completer<TextPreview>();
      final second = Completer<TextPreview>();
      final cubit = TextEditorCubit(
        Graphic(text: 'old'),
        loader: (g) => g.text == 'old' ? first.future : second.future,
      );
      cubit.update(cubit.state.graphic);
      time.elapse(previewWindow);
      cubit.update(cubit.state.graphic.copyWith(text: 'new'));
      time.elapse(previewWindow);
      final expected = TextPreview(Uint8List(0), const Size(10, 20), const []);
      second.complete(expected);
      time.flushMicrotasks();
      first.complete(TextPreview(Uint8List(0), const Size(1, 1), const []));
      time.flushMicrotasks();
      expect(cubit.state.preview, same(expected));
      expect(cubit.state.graphic.text, 'new');
      unawaited(cubit.close());
      time.flushMicrotasks();
    });
  });
  test('empty and invalid size clear preview without rendering', () {
    fakeAsync((time) {
      var calls = 0;
      final cubit = TextEditorCubit(
        Graphic(text: ''),
        loader: (_) async {
          calls++;
          throw StateError('unexpected');
        },
      );
      cubit.update(cubit.state.graphic);
      expect(cubit.state.valid, false);
      cubit.update(Graphic(text: 'valid', fontSize: double.infinity));
      expect(cubit.state.valid, false);
      expect(cubit.state.busy, false);
      time.elapse(previewWindow);
      expect(calls, 0);
      unawaited(cubit.close());
      time.flushMicrotasks();
    });
  });
  test('render failure never leaves a stale accepted preview', () {
    fakeAsync((time) {
      final accepted = TextPreview(Uint8List(0), const Size(10, 20), const []);
      final cubit = TextEditorCubit(
        Graphic(text: 'x'),
        loader: (graphic) => graphic.text == 'x'
            ? Future.value(accepted)
            : Future.error(const FormatException()),
      );
      cubit.update(cubit.state.graphic);
      time.elapse(previewWindow);
      expect(cubit.state.preview, same(accepted));
      cubit.update(cubit.state.graphic.copyWith(text: 'rejected'));
      expect(cubit.state.preview, isNull);
      expect(cubit.state.busy, true);
      time.elapse(previewWindow);
      expect(cubit.state.error, isNotNull);
      expect(cubit.state.preview, isNull);
      expect(cubit.state.busy, false);
      unawaited(cubit.close());
      time.flushMicrotasks();
    });
  });
  test('close cancels debounce and rejects in-flight preview completion', () {
    fakeAsync((time) {
      var calls = 0;
      final pending = Completer<TextPreview>();
      final cubit = TextEditorCubit(
        Graphic(text: 'pending'),
        loader: (_) {
          calls++;
          return pending.future;
        },
      );
      cubit.update(cubit.state.graphic);
      time.elapse(previewWindow);
      expect(calls, 1);
      cubit.update(cubit.state.graphic.copyWith(text: 'cancelled'));
      final stateBeforeClose = cubit.state;
      unawaited(cubit.close());
      pending.complete(TextPreview(Uint8List(0), const Size(1, 1), const []));
      time.flushMicrotasks();
      time.elapse(previewWindow);
      expect(calls, 1);
      expect(cubit.state, same(stateBeforeClose));
      expect(cubit.state.preview, isNull);
      expect(time.pendingTimers, isEmpty);
    });
  });
  test(
    'preview uses the same artwork geometry and retains original graphic',
    () async {
      final g = Graphic(
        text: 'Sample',
        fontSize: 32,
        bold: true,
        underline: true,
        x: 33,
        delay: 2,
      );
      final before = g.toJson();
      final store = ArtworkStore();
      final actual = await store.load(g);
      final preview = await renderTextPreview(g);
      expect(preview.size, actual.size);
      expect(preview.png.take(8), [137, 80, 78, 71, 13, 10, 26, 10]);
      expect(g.toJson(), before);
      await store.dispose();
    },
  );
  test(
    'switching back to bundled font explicitly removes embedded face only',
    () {
      final original = Graphic(
        text: 'Keep',
        font: 'Custom',
        fontData: 'embedded',
        x: 25,
        formatRuns: const [TextFormatRun(start: 0, length: 4, bold: true)],
      );
      final edited = original.copyWith(font: 'Noto Sans', clearFontData: true);
      expect(edited.fontData, isNull);
      expect(edited.id, original.id);
      expect(edited.x, 25);
      expect(edited.formatRuns, original.formatRuns);
      expect(original.fontData, 'embedded');
    },
  );
}
