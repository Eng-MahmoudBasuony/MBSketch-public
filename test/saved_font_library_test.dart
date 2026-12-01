import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/text_editing/data/saved_font_library.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Uint8List regular, bold;
  setUpAll(() async {
    final regularData = await rootBundle.load(
      'assets/fonts/NotoSans-Regular.ttf',
    );
    regular = regularData.buffer.asUint8List(
      regularData.offsetInBytes,
      regularData.lengthInBytes,
    );
    final boldData = await rootBundle.load('assets/fonts/NotoSans-Bold.ttf');
    bold = boldData.buffer.asUint8List(
      boldData.offsetInBytes,
      boldData.lengthInBytes,
    );
  });

  test('imported font remains available without its original file', () async {
    final previous = SharedPreferencesAsyncPlatform.instance;
    addTearDown(() => SharedPreferencesAsyncPlatform.instance = previous);
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final disk = <String, Uint8List>{};
    var writes = 0;
    SavedFontLibrary library() => SavedFontLibrary(
      readBytes: (id) async => disk[id],
      writeBytes: (id, bytes) async {
        writes++;
        disk[id] = Uint8List.fromList(bytes);
      },
      deleteBytes: (id) async => disk.remove(id),
    );

    final imported = await library().save('My Family Regular.TTF', regular);
    expect(imported.name, 'My Family Regular');
    expect(await library().load(imported), regular);
    expect((await library().list()).single.id, imported.id);

    final duplicate = await library().save('renamed-copy.ttf', regular);
    expect(duplicate.id, imported.id);
    expect(await library().list(), hasLength(1));
    expect(writes, 1);
  });

  test(
    'removing saved font keeps unrelated faces and clears its copy',
    () async {
      final previous = SharedPreferencesAsyncPlatform.instance;
      addTearDown(() => SharedPreferencesAsyncPlatform.instance = previous);
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      final disk = <String, Uint8List>{};
      final library = SavedFontLibrary(
        readBytes: (id) async => disk[id],
        writeBytes: (id, bytes) async => disk[id] = Uint8List.fromList(bytes),
        deleteBytes: (id) async => disk.remove(id),
      );
      final first = await library.save('First.ttf', regular);
      final second = await library.save('Second.ttf', bold);

      await library.remove(first);

      final remaining = await library.list();
      expect(remaining.map((font) => font.id), [second.id]);
      expect(disk.containsKey(first.id), isFalse);
      expect(await library.load(second), bold);
    },
  );

  test('invalid and oversized files are rejected before persistence', () async {
    final previous = SharedPreferencesAsyncPlatform.instance;
    addTearDown(() => SharedPreferencesAsyncPlatform.instance = previous);
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    var writes = 0;
    final library = SavedFontLibrary(
      readBytes: (_) async => null,
      writeBytes: (_, _) async => writes++,
      deleteBytes: (_) async {},
    );

    await expectLater(
      library.save('not-a-font.ttf', Uint8List.fromList(List.filled(12, 1))),
      throwsFormatException,
    );
    expect(writes, 0);
    expect(await library.list(), isEmpty);
  });
}
