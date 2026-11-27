import 'dart:async';
import 'dart:typed_data';

import 'package:ffmpeg_kit_flutter_new/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new/ffmpeg_kit_config.dart';
import 'package:ffmpeg_kit_flutter_new/return_code.dart';

import 'export_cancellation.dart';
import '../features/export_session/domain/export_delivery_result.dart';
import 'frame_pipe_transfer.dart';

/// Shared bounded frame-pipe transport. The caller owns frame generation and
/// output files; this function owns the bundled encoder session and its FIFO.
Future<void> encodeFramesWithBundledFfmpeg(
  List<String> arguments,
  Stream<Uint8List> frames,
  ExportCancellation? cancellation,
) async {
  cancellation?.check();
  final pipe = await FFmpegKitConfig.registerNewFFmpegPipe();
  if (pipe == null) throw StateError('Unable to create the video frame pipe.');
  final done = Completer<void>();
  unawaited(
    done.future.then<void>((_) {}, onError: (Object _, StackTrace _) {}),
  );
  int? sessionId;
  Future<void>? stopping;
  Future<void> stopAndJoin() async {
    Object? stopError;
    StackTrace? stopStack;
    final requested = FFmpegKit.cancel(sessionId!).then<void>(
      (_) {},
      onError: (Object error, StackTrace stack) {
        stopError = error;
        stopStack = stack;
      },
    );
    try {
      await unblockCancelledEncoderPipe(pipe, done.future);
    } catch (error, stack) {
      stopError ??= error;
      stopStack ??= stack;
    }
    await requested;
    // A cancel request is not proof that a native session released its files.
    // Even on cancellation/error, join its real completion callback first.
    await done.future.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    if (stopError != null) Error.throwWithStackTrace(stopError!, stopStack!);
  }

  Future<void> stop() => stopping ??= stopAndJoin();
  Object? operationError;
  try {
    cancellation?.check();
    final args = arguments.map((a) => a == 'pipe:0' ? pipe : a).toList();
    final session = await FFmpegKit.executeWithArgumentsAsync(args, (
      session,
    ) async {
      if (done.isCompleted) return;
      try {
        final code = await session.getReturnCode();
        if (ReturnCode.isSuccess(code)) {
          done.complete();
        } else {
          done.completeError(
            StateError('Video encoding failed: ${await session.getOutput()}'),
          );
        }
      } catch (error, stack) {
        // A callback means native execution has ended even if retrieving its
        // metadata fails. Complete the join instead of stranding cancellation.
        if (!done.isCompleted) done.completeError(error, stack);
      }
    });
    sessionId = session.getSessionId();
    await transferEncodedFrames(
      pipe: pipe,
      frames: frames,
      encoderCompletion: done.future,
      stopEncoder: stop,
      cancellation: cancellation,
    );
    cancellation?.check();
  } catch (error) {
    operationError = error;
    rethrow;
  } finally {
    Object? cleanupError;
    StackTrace? cleanupStack;
    try {
      if (sessionId != null && !done.isCompleted) await stop();
    } catch (error, stack) {
      cleanupError = error;
      cleanupStack = stack;
    }
    try {
      await FFmpegKitConfig.closeFFmpegPipe(pipe);
    } catch (error, stack) {
      cleanupError ??= error;
      cleanupStack ??= stack;
    }
    if (cleanupError != null) {
      if (operationError != null) {
        throw ExportDeliveryFailure(operationError, cleanupError);
      }
      Error.throwWithStackTrace(cleanupError, cleanupStack!);
    }
  }
}
