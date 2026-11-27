import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/infrastructure/file_picker_memory.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  test('remembers independent folders and the last export format', () async {
    final memory = FilePickerMemory();
    await memory.rememberPath(PickerLocation.image, '/work/images/photo.png');
    await memory.rememberPath(PickerLocation.audio, '/work/audio/voice.wav');
    await memory.rememberExportFormat('mov');

    expect(await memory.directory(PickerLocation.image), '/work/images');
    expect(await memory.directory(PickerLocation.audio), '/work/audio');
    expect(await memory.directory(PickerLocation.svg), isNull);
    expect(await memory.lastExportFormat(), 'mov');
  });

  test('extracts POSIX and Windows parent folders safely', () {
    expect(parentDirectory('/work/images/photo.png'), '/work/images');
    expect(parentDirectory(r'C:\work\audio\voice.wav'), 'C:/work/audio');
    expect(parentDirectory('voice.wav'), isNull);
  });
}
