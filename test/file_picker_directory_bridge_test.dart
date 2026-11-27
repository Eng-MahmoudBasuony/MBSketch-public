import 'package:file_picker_darwin/file_picker_darwin.dart';
import 'package:file_picker_platform_interface/file_picker_platform_interface.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/infrastructure/file_picker_memory.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late List<MethodCall> calls;
  List<Map<String, Object>>? response;
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final previous = FilePickerPlatform.instance;
    final picker = FilePickerDarwin();
    FilePickerPlatform.instance = picker;
    calls = [];
    response = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(picker.methodChannel, (call) async {
          calls.add(call);
          return response;
        });
    addTearDown(() {
      FilePickerPlatform.instance = previous;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(picker.methodChannel, null);
    });
  });

  test('single import reopens last folder through native bridge after a new session', () async {
    response = [
      {
        'name': 'photo.png',
        'path': '/Users/test/رسومات الحلقة/photo.png',
        'size': 12,
      },
    ];
    final first = await FilePickerMemory().pickFile(
      PickerLocation.image,
      extensions: ['png'],
    );
    expect(first!.path, '/Users/test/رسومات الحلقة/photo.png');
    expect((calls.single.arguments as Map)['initialDirectory'], isNull);
    response = null;
    final result = await FilePickerMemory().pickFile(
      PickerLocation.image,
      extensions: ['png'],
    );
    expect(result, isNull);
    expect(
      (calls.last.arguments as Map)['initialDirectory'],
      '/Users/test/رسومات الحلقة',
    );
    expect((calls.last.arguments as Map)['allowMultipleSelection'], false);
    expect((calls.last.arguments as Map)['allowedExtensions'], ['png']);
    expect(
      await FilePickerMemory().directory(PickerLocation.image),
      '/Users/test/رسومات الحلقة',
    );
  });

  test('SVG single and batch imports share their folder without changing other categories', () async {
    final memory = FilePickerMemory();
    await memory.rememberPath(PickerLocation.audio, '/sound/voice.wav');
    response = [
      {'name': 'one.svg', 'path': '/art/one.svg', 'size': 12},
      {'name': 'two.svg', 'path': '/art/two.svg', 'size': 14},
    ];
    final files = await memory.pickFiles(
      PickerLocation.svg,
      extensions: ['svg'],
    );
    expect(files.length, 2);
    expect((calls.last.arguments as Map)['allowMultipleSelection'], true);
    response = [];
    expect(
      await FilePickerMemory().pickFiles(
        PickerLocation.svg,
        extensions: ['svg'],
      ),
      isEmpty,
    );
    expect((calls.last.arguments as Map)['initialDirectory'], '/art');
    await memory.pickFile(PickerLocation.svg, extensions: ['svg']);
    expect((calls.last.arguments as Map)['initialDirectory'], '/art');
    expect(await memory.directory(PickerLocation.audio), '/sound');
    expect(await memory.directory(PickerLocation.image), isNull);
    expect(await memory.directory(PickerLocation.svg), '/art');
  });
}
