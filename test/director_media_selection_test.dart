import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/media/application/audio_file_reader.dart';
import 'package:mbsketch/features/video_director/domain/director_media_selection.dart';
import 'package:mbsketch/features/video_director/domain/director_reference.dart';
import 'package:mbsketch/features/video_director/presentation/director/director_cubit.dart';

import 'script_studio_test.dart' show FakeStudioAi;
import 'video_director_cubit_test.dart' show Sessions, Tools;

class MediaDirector extends DirectorCubit {
  MediaDirector()
    : super(
        projectId: 'media',
        ai: FakeStudioAi(),
        tools: Tools(),
        repository: Sessions(),
        model: () => 'test',
        effort: () => '',
      );
  final images = <String>[];
  final recordings = <String>[];
  @override
  Future<void> attachImage(
    DirectorImageRole role,
    String name,
    Uint8List bytes,
  ) async => images.add(name);
  @override
  Future<void> attachRecording(SceneAudioFile file) async =>
      recordings.add(file.name);
}

void main() {
  test(
    'cancelled picker preserves state and admits the next selection',
    () async {
      final director = MediaDirector();
      addTearDown(director.close);
      final before = director.state;
      await director.importRecording(() async => null, isOpen: () => true);
      expect(director.state, same(before));
      await director.importRecording(
        () async => DirectorMediaSelection(
          name: 'lesson.wav',
          length: () async => 3,
          readBytes: () async => Uint8List(3),
        ),
        isOpen: () => true,
      );
      expect(director.recordings, ['lesson.wav']);
    },
  );
  test('pending picker suppresses duplicate requests and ignores completion after view closes', () async {
    final director = MediaDirector();
    addTearDown(director.close);
    final pending = Completer<DirectorMediaSelection?>();
    var open = true;
    var duplicateCalls = 0;
    var reads = 0;
    final selecting = director.importRecording(
      () => pending.future,
      isOpen: () => open,
    );
    await director.importRecording(() async {
      duplicateCalls++;
      return null;
    }, isOpen: () => true);
    open = false;
    pending.complete(
      DirectorMediaSelection(
        name: 'late.wav',
        length: () async {
          reads++;
          return 3;
        },
        readBytes: () async => Uint8List(3),
      ),
    );
    await selecting;
    expect(duplicateCalls, 0);
    expect(reads, 0);
    expect(director.recordings, isEmpty);
  });
  test('oversized image is rejected before allocation without replacing conversation errors', () async {
    final director = MediaDirector();
    addTearDown(director.close);
    var reads = 0;
    director.emit(
      director.state.copyWith(error: 'existing conversation error'),
    );
    await director.importImage(
      DirectorImageRole.target,
      () async => DirectorMediaSelection(
        name: 'large.png',
        length: () async => directorImageByteLimit + 1,
        readBytes: () async {
          reads++;
          return Uint8List(0);
        },
      ),
      isOpen: () => true,
    );
    expect(reads, 0);
    expect(director.images, isEmpty);
    expect(director.state.error, 'existing conversation error');
    expect(director.state.mediaImportError, isNotEmpty);
  });
  test(
    'late image read cannot attach or report an error after Cubit closes',
    () async {
      final director = MediaDirector();
      final bytes = Completer<Uint8List>();
      final reading = Completer<void>();
      final selecting = director.importImage(
        DirectorImageRole.style,
        () async => DirectorMediaSelection(
          name: 'late.png',
          length: () async => 3,
          readBytes: () {
            reading.complete();
            return bytes.future;
          },
        ),
        isOpen: () => true,
      );
      await reading.future;
      await director.close();
      bytes.completeError(StateError('late IO failure'));
      await selecting;
      expect(director.images, isEmpty);
      expect(director.state.mediaImportError, isEmpty);
    },
  );
}
