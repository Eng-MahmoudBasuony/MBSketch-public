import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/video_director/domain/director_protocol.dart';
import 'package:mbsketch/features/video_director/domain/director_session.dart';
import 'package:mbsketch/features/video_director/infrastructure/director_repository_io.dart';

void main() {
  test('atomic conversation writes preserve bilingual history and isolate project keys', () async {
    final directory = await Directory.systemTemp.createTemp(
      'director-repository-test-',
    );
    try {
      final repository = FileDirectorRepository(directory);
      final first = DirectorSession(
        projectId: '../first',
        messages: const [DirectorMessage('user', 'مرحبا Hello')],
      );
      final second = DirectorSession(
        projectId: 'second',
        messages: const [DirectorMessage('assistant', 'خطة مستقلة')],
      );
      await Future.wait([
        repository.write(first),
        repository.write(second),
        repository.write(
          first.append(const DirectorMessage('assistant', 'خطوة جديدة')),
        ),
      ]);
      final restored = await FileDirectorRepository(directory).read('../first');
      expect(restored!.messages.map((m) => m.text), [
        'مرحبا Hello',
        'خطوة جديدة',
      ]);
      expect(
        (await repository.read('second'))!.messages.single.text,
        'خطة مستقلة',
      );
      expect(await repository.read('unknown'), isNull);
      final files = await directory.list().toList();
      expect(files.length, 2);
      expect(files.every((f) => f.path.endsWith('.json')), isTrue);
      await (files.first as File).writeAsString('{broken');
      final corruptId =
          (await (files.last as File).readAsString()).contains('second')
          ? '../first'
          : 'second';
      await expectLater(repository.read(corruptId), throwsFormatException);
    } finally {
      await directory.delete(recursive: true);
    }
  });
}
