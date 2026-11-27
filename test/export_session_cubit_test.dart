import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/export_session/application/export_session_cubit.dart';
import 'package:mbsketch/features/export_session/domain/export_artifact.dart';
import 'package:mbsketch/infrastructure/export_cancellation.dart';

class _Artifact implements ExportArtifact {
  int disposals = 0;
  Object? failCleanupOnce;
  bool disposed = false;
  @override
  Uint8List? get bytes => disposed ? null : Uint8List.fromList([1, 2, 3]);
  @override
  String? get filePath => '/owned/temporary/video';
  @override
  Future<Uint8List> readAsBytes() =>
      throw StateError('Native delivery must not materialize video bytes.');
  @override
  Future<void> dispose() async {
    if (disposed) return;
    disposals++;
    final failure = failCleanupOnce;
    failCleanupOnce = null;
    if (failure != null) throw failure;
    disposed = true;
  }
}

void main() {
  test(
    'success owns the artifact through delivery and releases it once',
    () async {
      final artifact = _Artifact();
      final phases = <ExportSessionPhase>[];
      final session = ExportSessionCubit(
        encode: (_, progress) async {
          progress(1);
          return artifact;
        },
        deliver: (value, _) async {
          expect(value, same(artifact));
          expect(artifact.disposed, isFalse);
          return const ExportDeliveryResult.saved();
        },
      );
      final subscription = session.stream.listen(
        (state) => phases.add(state.phase),
      );
      final completed = session.stream.firstWhere(
        (state) => state.phase == ExportSessionPhase.completed,
      );
      expect(await session.run(), isTrue);
      await completed;
      expect(session.state.phase, ExportSessionPhase.completed);
      expect(session.state.progress, 1);
      expect(artifact.disposals, 1);
      expect(
        phases,
        containsAllInOrder([
          ExportSessionPhase.encoding,
          ExportSessionPhase.delivering,
          ExportSessionPhase.completed,
        ]),
      );
      await session.close();
      await subscription.cancel();
      expect(artifact.disposals, 1);
    },
  );

  for (final closeOwner in [false, true]) {
    test(
      'cancel before encoder starts avoids allocating retired work, close=$closeOwner',
      () async {
        var encodes = 0;
        final session = ExportSessionCubit(
          encode: (_, _) async {
            encodes++;
            return _Artifact();
          },
          deliver: (_, _) async => const ExportDeliveryResult.saved(),
        );
        final running = session.run();
        final Future<void>? closing;
        if (closeOwner) {
          closing = session.close();
        } else {
          closing = null;
          session.cancel();
        }
        expect(await running, isFalse);
        if (closing != null) await closing;
        expect(encodes, 0);
        expect(session.state.phase, ExportSessionPhase.cancelled);
        await session.close();
      },
    );
  }

  test(
    'late artifact after cancellation is cleaned without delivery',
    () async {
      final ready = Completer<void>(), encoded = Completer<ExportArtifact>();
      final artifact = _Artifact();
      var deliveries = 0;
      final session = ExportSessionCubit(
        encode: (_, _) {
          ready.complete();
          return encoded.future;
        },
        deliver: (_, _) async {
          deliveries++;
          return const ExportDeliveryResult.saved();
        },
      );
      final running = session.run();
      await ready.future;
      session.cancel();
      encoded.complete(artifact);
      expect(await running, isFalse);
      expect(deliveries, 0);
      expect(artifact.disposals, 1);
      expect(session.state.phase, ExportSessionPhase.cancelled);
      await session.close();
    },
  );

  test('destination cancellation releases its borrowed artifact', () async {
    final artifact = _Artifact();
    final session = ExportSessionCubit(
      encode: (_, _) async => artifact,
      deliver: (_, _) async => const ExportDeliveryResult.cancelled(),
    );
    expect(await session.run(), isFalse);
    expect(session.state.phase, ExportSessionPhase.cancelled);
    expect(session.state.error, isNull);
    expect(artifact.disposals, 1);
    await session.close();
  });

  test(
    'encoding failure supports retry with a fresh cancellation lifetime',
    () async {
      final failure = StateError('encoder failed');
      final artifact = _Artifact();
      final cancellations = <ExportCancellation>[];
      void Function(double)? oldProgress;
      final secondStarted = Completer<void>(),
          secondEncoded = Completer<ExportArtifact>();
      final session = ExportSessionCubit(
        encode: (cancellation, progress) {
          cancellations.add(cancellation);
          if (cancellations.length == 1) {
            oldProgress = progress;
            return Future.error(failure);
          }
          secondStarted.complete();
          return secondEncoded.future;
        },
        deliver: (_, _) async => const ExportDeliveryResult.saved(),
      );
      expect(await session.run(), isFalse);
      expect(session.state.error, same(failure));
      final retry = session.run();
      await secondStarted.future;
      oldProgress!(1);
      expect(session.state.progress, 0);
      expect(cancellations.last, isNot(same(cancellations.first)));
      secondEncoded.complete(artifact);
      expect(await retry, isTrue);
      expect(session.state.error, isNull);
      await session.close();
    },
  );

  test(
    'delivery failure preserves primary error and releases output',
    () async {
      final artifact = _Artifact(),
          failure = StateError('destination unavailable');
      final session = ExportSessionCubit(
        encode: (_, _) async => artifact,
        deliver: (_, _) => Future.error(failure),
      );
      expect(await session.run(), isFalse);
      expect(session.state.error, same(failure));
      expect(artifact.disposals, 1);
      await session.close();
    },
  );

  test('close waits for a late encoding result before cleanup and suppresses delivery', () async {
    final ready = Completer<void>(), encoded = Completer<ExportArtifact>();
    final artifact = _Artifact();
    final session = ExportSessionCubit(
      encode: (_, _) {
        ready.complete();
        return encoded.future;
      },
      deliver: (_, _) => throw StateError('closed owner must not deliver'),
    );
    final running = session.run();
    await ready.future;
    final closing = session.close();
    expect(session.close(), same(closing));
    expect(session.isClosed, isFalse);
    encoded.complete(artifact);
    expect(await running, isFalse);
    await closing;
    expect(session.isClosed, isTrue);
    expect(artifact.disposals, 1);
    expect(await session.run(), isFalse);
  });

  test(
    'close cannot dispose a source while native delivery still borrows it',
    () async {
      final artifact = _Artifact();
      final ready = Completer<void>(),
          saved = Completer<ExportDeliveryResult>();
      final session = ExportSessionCubit(
        encode: (_, _) async => artifact,
        deliver: (_, _) {
          ready.complete();
          return saved.future;
        },
      );
      final running = session.run();
      await ready.future;
      final closing = session.close();
      expect(artifact.disposals, 0);
      saved.complete(const ExportDeliveryResult.saved());
      expect(
        await running,
        isTrue,
        reason:
            'A committed destination remains saved after late cancellation.',
      );
      await closing;
      expect(artifact.disposals, 1);
      expect(session.state.succeeded, isTrue);
    },
  );

  test(
    'close still releases an artifact when the pending delivery fails',
    () async {
      final artifact = _Artifact();
      final failure = StateError('destination failed during owner close');
      final ready = Completer<void>(),
          delivered = Completer<ExportDeliveryResult>();
      final session = ExportSessionCubit(
        encode: (_, _) async => artifact,
        deliver: (_, _) {
          ready.complete();
          return delivered.future;
        },
      );
      final running = session.run();
      await ready.future;
      final closing = session.close();
      expect(artifact.disposals, 0);
      delivered.completeError(failure);
      expect(await running, isFalse);
      await closing;
      expect(session.isClosed, isTrue);
      expect(session.state.error, same(failure));
      expect(artifact.disposals, 1);
    },
  );

  test('concurrent callers share one encoding and delivery attempt', () async {
    final encoded = Completer<ExportArtifact>();
    var encodes = 0, deliveries = 0;
    final session = ExportSessionCubit(
      encode: (_, _) {
        encodes++;
        return encoded.future;
      },
      deliver: (_, _) async {
        deliveries++;
        return const ExportDeliveryResult.saved();
      },
    );
    final first = session.run(), second = session.run();
    expect(second, same(first));
    encoded.complete(_Artifact());
    expect(await first, isTrue);
    expect(encodes, 1);
    expect(deliveries, 1);
    await session.close();
  });

  test('cleanup errors do not mask primary failure and owner close retries cleanup', () async {
    final primary = StateError('write failed'),
        cleanup = StateError('busy directory');
    final artifact = _Artifact()..failCleanupOnce = cleanup;
    final session = ExportSessionCubit(
      encode: (_, _) async => artifact,
      deliver: (_, _) => Future.error(primary),
    );
    expect(await session.run(), isFalse);
    expect(session.state.error, same(primary));
    expect(session.state.cleanupError, same(cleanup));
    await session.close();
    expect(artifact.disposals, 2);
    expect(artifact.disposed, isTrue);
  });

  test(
    'cleanup error cannot turn a committed save into export failure',
    () async {
      final cleanup = StateError('busy directory');
      final artifact = _Artifact()..failCleanupOnce = cleanup;
      final session = ExportSessionCubit(
        encode: (_, _) async => artifact,
        deliver: (_, _) async => const ExportDeliveryResult.saved(),
      );
      expect(await session.run(), isTrue);
      expect(session.state.succeeded, isTrue);
      expect(session.state.error, isNull);
      expect(session.state.cleanupError, same(cleanup));
      await session.close();
      expect(artifact.disposed, isTrue);
    },
  );

  test(
    'resolving source cleanup retains an independent destination warning',
    () async {
      final destinationWarning = StateError(
        'native replacement directory cleanup',
      );
      final artifact = _Artifact()..failCleanupOnce = StateError('source busy');
      final session = ExportSessionCubit(
        encode: (_, _) async => artifact,
        deliver: (_, _) async =>
            ExportDeliveryResult.saved(cleanupError: destinationWarning),
      );
      expect(await session.run(), isTrue);
      await session.close();
      expect(artifact.disposed, isTrue);
      expect(session.state.cleanupError, same(destinationWarning));
      expect(session.state.succeeded, isTrue);
    },
  );

  test(
    'browser handoff is download initiation and progress is bounded/monotonic',
    () async {
      final session = ExportSessionCubit(
        encode: (_, progress) async {
          progress(double.nan);
          progress(double.infinity);
          progress(-2);
          progress(2);
          progress(.1);
          return _Artifact();
        },
        deliver: (_, _) async => const ExportDeliveryResult.downloadStarted(),
      );
      expect(await session.run(), isTrue);
      expect(session.state.delivery?.kind, ExportDeliveryKind.downloadStarted);
      expect(session.state.progress, 1);
      await session.close();
    },
  );
}
