import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:file_picker_darwin/file_picker_darwin.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/platform/audio_picker.dart';
import 'package:mbsketch/core/platform/file_picker_memory.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

final class _File extends DarwinPlatformFile {
  _File(String name) : super(name: name, uri: Uri.file('/fixture/$name'));
  int reads = 0;
  @override
  Future<int> length() async => 1;
  @override
  Future<Uint8List> readAsBytes() async => Uint8List.fromList([++reads]);
}

class _Picker extends FilePickerMemory {
  final files = <_File>[];
  @override
  Future<PlatformFile?> pickFile(
    PickerLocation location, {
    required List<String> extensions,
  }) async => (await pickFiles(location, extensions: extensions)).firstOrNull;
  @override
  Future<List<PlatformFile>> pickFiles(
    PickerLocation location, {
    required List<String> extensions,
  }) async {
    expect(location, PickerLocation.audio);
    expect(extensions, ['mp3', 'wav', 'm4a', 'aac', 'ogg']);
    return files;
  }
}

void main() {
  test('audio picker handles cancellation, preserves order and defers reading bytes', () async {
    final old = SharedPreferencesAsyncPlatform.instance;
    addTearDown(() => SharedPreferencesAsyncPlatform.instance = old);
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final picker = _Picker();
    expect(await picker.pickAudioFile(), isNull);
    expect(await picker.pickAudioFiles(), isEmpty);
    picker.files.addAll([_File('B.wav'), _File('A.mp3')]);
    final single = await picker.pickAudioFile();
    final files = await picker.pickAudioFiles();
    expect(files.map((f) => f.name), ['B.wav', 'A.mp3']);
    expect(single!.size, 1);
    expect(picker.files.map((f) => f.reads), [0, 0]);
    await files.last.read();
    expect(picker.files.map((f) => f.reads), [0, 1]);
  });
}
