import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/video_annotation/presentation/export/video_export_cubit.dart';
import 'package:mbsketch/features/video_annotation/domain/export/video_export_work.dart';
import 'package:mbsketch/features/video_annotation/domain/contracts/video_mp4_encoder.dart';
import 'package:mbsketch/core/media/export_cancellation.dart';

import 'video_ink_plan_test.dart' as fixture;

class Output implements EncodedVideo {
  int closes = 0;
  Object? closeError;
  @override
  String get path => '/owned/staging.mp4';
  @override
  Future<void> close() async {
    closes++;
    if (closeError != null) throw closeError!;
  }
}

class Render implements VideoExportWork {
  final completion = Completer<EncodedVideo>();
  int cancellations = 0;
  @override
  Future<EncodedVideo> get result => completion.future;
  @override
  void cancel() => cancellations++;
}

class Publication implements VideoExportPublication {
  final completion = Completer<String?>();
  int cancellations = 0;
  @override
  Future<String?> get result => completion.future;
  @override
  void cancel() => cancellations++;
}

class Publisher implements VideoExportPublisher {
  final publication = Publication();
  EncodedVideo? borrowed;
  String? name;
  int calls = 0;
  @override
  VideoExportPublication publish(EncodedVideo video, String suggestedName) {
    calls++;
    borrowed = video;
    name = suggestedName;
    return publication;
  }
}

void main() {
  test('publication teardown failure reports saved path and cleans encoded staging', () async {
    final render = Render(), publisher = Publisher(), output = Output();
    final owner = VideoExportCubit(
      createExport: (_, _) => render,
      publisher: publisher,
    );
    addTearDown(owner.close);
    final work = owner.start(fixture.fixture(), 'video.mp4');
    render.completion.complete(output);
    await Future<void>.delayed(Duration.zero);
    final failure = VideoExportPublicationFailure(
      StateError('Grant teardown failed'),
      committedPath: '/committed/video.mp4',
    );
    publisher.publication.completion.completeError(failure);
    await work;
    expect(owner.state.phase, VideoExportPhase.failed);
    expect(owner.state.path, '/committed/video.mp4');
    expect(owner.state.error, same(failure));
    expect(output.closes, 1);
  });
  test(
    'export captures a snapshot and cleans staging only after publication',
    () async {
      final source = fixture.fixture(),
          render = Render(),
          publisher = Publisher();
      final output = Output();
      late void Function(int, int) progress;
      final owner = VideoExportCubit(
        createExport: (snapshot, callback) {
          expect(snapshot, same(source));
          progress = callback;
          return render;
        },
        publisher: publisher,
      );
      addTearDown(owner.close);
      final work = owner.start(source, 'شرح.mp4');
      expect(() => owner.start(source, 'duplicate.mp4'), throwsStateError);
      progress(1, 100);
      expect(owner.state.completed, 0);
      progress(100, 100);
      expect(owner.state.completed, 100);
      render.completion.complete(output);
      await Future<void>.delayed(Duration.zero);
      expect(owner.state.phase, VideoExportPhase.saving);
      expect(output.closes, 0);
      expect(publisher.borrowed, same(output));
      expect(publisher.name, 'شرح.mp4');
      publisher.publication.completion.complete('/selected/شرح.mp4');
      await work;
      expect(owner.state.phase, VideoExportPhase.succeeded);
      expect(owner.state.path, '/selected/شرح.mp4');
      expect(output.closes, 1);
      expect(source.title, fixture.fixture().title);
    },
  );

  test(
    'cancelled render cannot open destination selection or leak output',
    () async {
      final render = Render(), publisher = Publisher(), output = Output();
      final owner = VideoExportCubit(
        createExport: (_, _) => render,
        publisher: publisher,
      );
      addTearDown(owner.close);
      final work = owner.start(fixture.fixture(), 'video.mp4');
      owner.cancel();
      owner.cancel();
      expect(render.cancellations, 1);
      render.completion.complete(output);
      await work;
      expect(owner.state.phase, VideoExportPhase.cancelled);
      expect(publisher.calls, 0);
      expect(output.closes, 1);
    },
  );

  test(
    'close cancels publication and awaits borrowed staging before release',
    () async {
      final render = Render(), publisher = Publisher(), output = Output();
      final owner = VideoExportCubit(
        createExport: (_, _) => render,
        publisher: publisher,
      );
      final work = owner.start(fixture.fixture(), 'video.mp4');
      render.completion.complete(output);
      await Future<void>.delayed(Duration.zero);
      var closed = false;
      final closing = owner.close().then((_) => closed = true);
      await Future<void>.delayed(Duration.zero);
      expect(closed, isFalse);
      expect(output.closes, 0);
      expect(publisher.publication.cancellations, 1);
      publisher.publication.completion.completeError(ExportCancelled());
      await work;
      await closing;
      expect(output.closes, 1);
      expect(owner.isClosed, isTrue);
    },
  );

  test(
    'cancellation after atomic commit preserves the successful saved path',
    () async {
      final render = Render(), publisher = Publisher(), output = Output();
      final owner = VideoExportCubit(
        createExport: (_, _) => render,
        publisher: publisher,
      );
      addTearDown(owner.close);
      final work = owner.start(fixture.fixture(), 'video.mp4');
      render.completion.complete(output);
      await Future<void>.delayed(Duration.zero);
      owner.cancel();
      publisher.publication.completion.complete('/committed/video.mp4');
      await work;
      expect(owner.state.phase, VideoExportPhase.succeeded);
      expect(owner.state.path, '/committed/video.mp4');
      expect(output.closes, 1);
    },
  );

  test(
    'failed publication is not hidden by cancellation and releases staging',
    () async {
      final render = Render(), publisher = Publisher(), output = Output();
      final owner = VideoExportCubit(
        createExport: (_, _) => render,
        publisher: publisher,
      );
      addTearDown(owner.close);
      final work = owner.start(fixture.fixture(), 'video.mp4');
      render.completion.complete(output);
      await Future<void>.delayed(Duration.zero);
      owner.cancel();
      final error = StateError('Destination changed');
      publisher.publication.completion.completeError(error);
      await work;
      expect(owner.state.phase, VideoExportPhase.failed);
      expect(owner.state.error, same(error));
      expect(output.closes, 1);
    },
  );

  test(
    'cleanup failure retains a committed path without claiming clean success',
    () async {
      final render = Render(), publisher = Publisher(), output = Output();
      final owner = VideoExportCubit(
        createExport: (_, _) => render,
        publisher: publisher,
      );
      addTearDown(owner.close);
      final work = owner.start(fixture.fixture(), 'video.mp4');
      render.completion.complete(output);
      await Future<void>.delayed(Duration.zero);
      output.closeError = StateError('Cleanup failed');
      publisher.publication.completion.complete('/committed/video.mp4');
      await work;
      expect(owner.state.phase, VideoExportPhase.failed);
      expect(owner.state.path, '/committed/video.mp4');
      expect(output.closes, 1);
    },
  );
}
