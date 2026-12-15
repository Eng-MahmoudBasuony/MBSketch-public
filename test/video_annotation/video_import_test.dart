import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/video_annotation/presentation/workspace/video_import_cubit.dart';
import 'package:mbsketch/features/video_annotation/domain/contracts/video_inspector.dart';
import 'package:mbsketch/features/video_annotation/domain/sessions/video_document_cubit.dart';
import 'package:mbsketch/features/video_annotation/domain/video_source.dart';

import 'video_document_test.dart' as fixture;

class Inspection implements VideoInspection {
  final completion = Completer<VideoSource>();
  int cancellations = 0;
  @override
  Future<VideoSource> get result => completion.future;
  @override
  void cancel() {
    cancellations++;
  }
}

class Inspector implements VideoInspector {
  final operations = <Inspection>[];
  @override
  VideoInspection inspect(String path) {
    final operation = Inspection();
    operations.add(operation);
    return operation;
  }
}

void main() {
  test(
    'replacement and close cancel only owned jobs and reject stale results',
    () async {
      final inspector = Inspector();
      final cubit = VideoImportCubit(inspector);
      final a = cubit.inspect('a'), b = cubit.inspect('b');
      expect(inspector.operations.first.cancellations, 1);
      final accepted = fixture.source();
      inspector.operations.last.completion.complete(accepted);
      await b;
      inspector.operations.first.completion.completeError(
        StateError('old failure'),
      );
      await a;
      expect(cubit.state.source, same(accepted));
      expect(cubit.state.error, isNull);
      final c = cubit.inspect('c');
      final job = inspector.operations.last;
      cubit.cancel();
      job.completion.complete(fixture.source(fingerprint: 'stale'));
      await c;
      expect(cubit.state.source, same(accepted));
      expect(job.cancellations, 1);
      final d = cubit.inspect('d');
      await cubit.close();
      inspector.operations.last.completion.complete(accepted);
      await d;
      expect(inspector.operations.last.cancellations, 1);
    },
  );
  test(
    'failed candidate retains valid source and verified relink is one Undo',
    () async {
      final inspector = Inspector();
      final import = VideoImportCubit(inspector);
      addTearDown(import.close);
      final prepare = import.inspect('video');
      inspector.operations.last.completion.complete(fixture.source());
      await prepare;
      final fail = import.inspect('bad');
      inspector.operations.last.completion.completeError(StateError('bad'));
      await fail;
      expect(import.state.phase, VideoImportPhase.failed);
      expect(import.state.source!.fingerprint, 'source-a');
      final before = fixture.document();
      final document = VideoDocumentCubit(before);
      addTearDown(document.close);
      final relocated = VideoSource(
        path: '/new/video.mov',
        fingerprint: before.source.fingerprint,
        width: before.source.width,
        height: before.source.height,
        duration: before.source.duration,
        frameTimes: before.source.frameTimes,
      );
      expect(document.relinkSource(relocated), isTrue);
      expect(
        document.state.document.targets.single,
        same(before.targets.single),
      );
      document.undo();
      expect(document.state.document, same(before));
      document.redo();
      expect(document.state.document.source, same(relocated));
      expect(document.relinkSource(relocated), isFalse);
      expect(
        () => document.relinkSource(fixture.source(fingerprint: 'different')),
        throwsStateError,
      );
      expect(document.state.document.source, same(relocated));
    },
  );
}
