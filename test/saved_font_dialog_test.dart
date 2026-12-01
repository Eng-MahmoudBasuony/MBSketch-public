import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/text_editing/presentation/text_editor/text_editor_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/text_editing/data/saved_font_library.dart';
import 'package:mbsketch/features/text_editing/presentation/text_editor/text_editor_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('local import is saved and selectable after its source is gone', (
    tester,
  ) async {
    final previous = SharedPreferencesAsyncPlatform.instance;
    addTearDown(() => SharedPreferencesAsyncPlatform.instance = previous);
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final data = await rootBundle.load('assets/fonts/NotoSans-Regular.ttf');
    final source = data.buffer.asUint8List(
      data.offsetInBytes,
      data.lengthInBytes,
    );
    final disk = <String, Uint8List>{};
    final library = SavedFontLibrary(
      preferences: SharedPreferencesAsync(),
      readBytes: (id) async => disk[id],
      writeBytes: (id, bytes) async => disk[id] = Uint8List.fromList(bytes),
      deleteBytes: (id) async => disk.remove(id),
    );
    var sourceAvailable = true;
    final preview = TextPreview(
      base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M/wHwAF/gL+X2HFVQAAAABJRU5ErkJggg==',
      ),
      const Size(1, 1),
      const [],
    );

    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showDialog<Graphic>(
                context: context,
                builder: (_) => TextEditorDialog(
                  graphic: Graphic(text: 'Sample'),
                  editing: false,
                  savedFonts: library,
                  pickFont: () async {
                    if (!sourceAvailable) return null;
                    sourceAvailable = false;
                    return ('My Offline Face.ttf', source);
                  },
                  previewLoader: (_) async => preview,
                ),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Import and save font (TTF / OTF)'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Font family · My Offline Face'), findsOneWidget);
    expect(await library.list(), hasLength(1));
    expect(sourceAvailable, isFalse);

    await tester.tap(find.text('Cancel'));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Open'));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Font family · Noto Sans'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Saved in MBSketch'), findsOneWidget);
    expect(find.text('My Offline Face'), findsOneWidget);
    await tester.tap(find.text('My Offline Face'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Font family · My Offline Face'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Cancel'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpWidget(const SizedBox());
  });
}
