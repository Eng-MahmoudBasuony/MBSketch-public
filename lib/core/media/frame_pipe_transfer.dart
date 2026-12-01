import 'dart:async';
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'export_cancellation.dart';

// A FIFO can be full or have no reader yet. Never block a Dart I/O worker in
// open/write: closing the consumer must not strand an export or its cancellation.
const _pipeRetryInterval = Duration(milliseconds: 2);
const _pipeBufferBytes = 64 * 1024;
// Give an actively draining reader a few event-loop turns before backing off.
// A fixed2ms delay for every small FIFO write would throttle normal exports.
const _fastPipeRetryCount = 4;
const _writeOnlyFlag = 1;
const _darwinNonBlockingFlag = 4;
const _linuxNonBlockingFlag = 2048;
const _noReaderError = 6;
const _interruptedError = 4;
const _darwinWouldBlockError = 35;
const _linuxWouldBlockError = 11;

/// Owns one FIFO descriptor, one bounded native buffer and the frame subscription.
/// The caller owns the FIFO path and encoder session; [stopEncoder] stops only
/// that session. At most one borrowed frame is retained, with no frame queue.
Future<void> transferEncodedFrames({
  required String pipe,
  required Stream<Uint8List> frames,
  required Future<void> encoderCompletion,
  required Future<void> Function() stopEncoder,
  ExportCancellation? cancellation,
}) async {
  cancellation?.check();
  if (!(Platform.isMacOS ||
      Platform.isIOS ||
      Platform.isLinux ||
      Platform.isAndroid)) {
    throw UnsupportedError('Video frame pipes require a POSIX host.');
  }
  Object? failure;
  StackTrace? failureStack;
  void Function()? interrupt;
  var encoderFinished = false;
  var inputEnded = false;
  void fail(Object error, StackTrace stack) {
    if (failure != null) return;
    failure = error;
    failureStack = stack;
    interrupt?.call();
  }

  unawaited(
    encoderCompletion.then<void>(
      (_) {
        encoderFinished = true;
        if (!inputEnded) {
          fail(
            StateError('Video encoding ended before frame input.'),
            StackTrace.current,
          );
        }
      },
      onError: (Object error, StackTrace stack) {
        encoderFinished = true;
        fail(error, stack);
      },
    ),
  );
  final remove = cancellation?.listen(
    () => fail(ExportCancelled(), StackTrace.current),
  );
  void check() {
    cancellation?.check();
    if (failure != null) Error.throwWithStackTrace(failure!, failureStack!);
  }

  Future<T> interruptible<T>(Future<T> work) {
    final result = Completer<T>();
    void abort() {
      if (!result.isCompleted) result.completeError(failure!, failureStack!);
    }

    // One active waiter: repeatedly racing a never-completed abort Future would
    // retain a listener per poll/frame for the entire export.
    interrupt = abort;
    unawaited(
      work.then<void>(
        (value) {
          if (!result.isCompleted) result.complete(value);
        },
        onError: (Object error, StackTrace stack) {
          if (!result.isCompleted) result.completeError(error, stack);
        },
      ),
    );
    if (failure != null) abort();
    return result.future.whenComplete(() {
      if (identical(interrupt, abort)) interrupt = null;
    });
  }

  final iterator = StreamIterator(frames);
  Pointer<Uint8> path = nullptr, buffer = nullptr;
  var descriptor = -1;
  Object? operationError;
  try {
    if (pipe.isEmpty || pipe.contains('\u0000')) {
      throw const FileSystemException('Invalid video frame pipe.');
    }
    final stat = await interruptible(FileStat.stat(pipe));
    if (stat.type != FileSystemEntityType.pipe) {
      throw FileSystemException('Invalid video frame pipe.', pipe);
    }
    final encodedPath = utf8.encode(pipe);
    path = _PipeSystem.allocate(encodedPath.length + 1);
    path.asTypedList(encodedPath.length + 1)
      ..setRange(0, encodedPath.length, encodedPath)
      ..[encodedPath.length] = 0;
    while (descriptor < 0) {
      check();
      // O_WRONLY excludes an artificial reader owned by this writer. Platform
      // O_NONBLOCK values come from Darwin/Linux fcntl.h, not app preferences.
      descriptor = _PipeSystem.open(
        path,
        _writeOnlyFlag |
            (Platform.isMacOS || Platform.isIOS
                ? _darwinNonBlockingFlag
                : _linuxNonBlockingFlag),
      );
      if (descriptor >= 0) break;
      final code = _PipeSystem.error;
      if (code != _noReaderError && code != _interruptedError) {
        _PipeSystem.throwIo(pipe, code); // ENXIO/EINTR
      }
      if (encoderFinished) {
        throw StateError('Video encoding ended before frame input.');
      }
      await interruptible(Future<void>.delayed(_pipeRetryInterval));
    }
    buffer = _PipeSystem.allocate(_pipeBufferBytes);
    final view = buffer.asTypedList(_pipeBufferBytes);
    var stalledWrites = 0;
    while (await interruptible(iterator.moveNext())) {
      check();
      final frame = iterator.current;
      for (var offset = 0; offset < frame.length;) {
        final count = math.min(_pipeBufferBytes, frame.length - offset);
        view.setRange(0, count, frame, offset);
        var written = 0;
        while (written < count) {
          check();
          final result = _PipeSystem.write(
            descriptor,
            buffer + written,
            count - written,
          );
          if (result > 0) {
            written += result;
            stalledWrites = 0;
          } else {
            final code = _PipeSystem.error;
            // EINTR retries immediately; EAGAIN yields so cancel/codec failures
            // can run even when the consumer has stopped draining its input.
            if (result < 0 && code == _interruptedError) continue;
            final again = Platform.isMacOS || Platform.isIOS
                ? _darwinWouldBlockError
                : _linuxWouldBlockError;
            if (result >= 0 || code != again) _PipeSystem.throwIo(pipe, code);
            await interruptible(
              Future<void>.delayed(
                stalledWrites++ < _fastPipeRetryCount
                    ? Duration.zero
                    : _pipeRetryInterval,
              ),
            );
          }
        }
        offset += count;
      }
    }
    inputEnded = true;
    _PipeSystem.close(descriptor);
    descriptor = -1;
    await interruptible(encoderCompletion);
    check();
  } catch (error) {
    operationError = error;
    rethrow;
  } finally {
    remove?.call();
    if (descriptor >= 0) _PipeSystem.close(descriptor);
    _PipeSystem.release(path);
    _PipeSystem.release(buffer);
    // A renderer may already be awaiting a native image. Cancel its subscription
    // now; its own finally releases that image when the pending render resolves.
    unawaited(iterator.cancel().catchError((Object _) {}));
    if (!encoderFinished) {
      try {
        await stopEncoder();
      } catch (_) {
        if (operationError == null) rethrow;
      }
    }
  }
}

/// Abort can arrive before the writer descriptor exists, while FFmpeg's FIFO
/// reader is still blocked in open(). A nonblocking writer open/close supplies
/// EOF without retaining an artificial reader or waiting on a Dart I/O worker.
/// The caller still joins actual encoder completion before unlinking the pipe.
Future<void> unblockCancelledEncoderPipe(
  String pipe,
  Future<void> encoderCompletion,
) async {
  var finished = false;
  unawaited(
    encoderCompletion.then<void>(
      (_) {
        finished = true;
      },
      onError: (Object _, StackTrace _) {
        finished = true;
      },
    ),
  );
  await Future<void>.value();
  if (finished) return;
  if (!(Platform.isMacOS ||
      Platform.isIOS ||
      Platform.isLinux ||
      Platform.isAndroid)) {
    throw UnsupportedError('Video frame pipes require a POSIX host.');
  }
  if (pipe.isEmpty || pipe.contains('\u0000')) {
    throw const FileSystemException('Invalid video frame pipe.');
  }
  final stat = await FileStat.stat(pipe);
  if (finished) return;
  if (stat.type != FileSystemEntityType.pipe) {
    throw FileSystemException('Invalid video frame pipe.', pipe);
  }
  final encoded = utf8.encode(pipe);
  final path = _PipeSystem.allocate(encoded.length + 1);
  try {
    path.asTypedList(encoded.length + 1)
      ..setRange(0, encoded.length, encoded)
      ..[encoded.length] = 0;
    while (!finished) {
      final descriptor = _PipeSystem.open(
        path,
        _writeOnlyFlag |
            (Platform.isMacOS || Platform.isIOS
                ? _darwinNonBlockingFlag
                : _linuxNonBlockingFlag),
      );
      if (descriptor >= 0) {
        _PipeSystem.close(descriptor);
        return;
      }
      final error = _PipeSystem.error;
      if (error != _noReaderError && error != _interruptedError) {
        _PipeSystem.throwIo(pipe, error);
      }
      await Future<void>.delayed(_pipeRetryInterval);
    }
  } finally {
    _PipeSystem.release(path);
  }
}

/// The only native dependency here is the operating system's existing C ABI.
/// No helper executable, dynamic asset, trust change or global signal handler.
class _PipeSystem {
  static final _library = DynamicLibrary.process();
  static final open = _library
      .lookupFunction<
        Int32 Function(Pointer<Uint8>, Int32),
        int Function(Pointer<Uint8>, int)
      >('open');
  static final write = _library
      .lookupFunction<
        IntPtr Function(Int32, Pointer<Uint8>, IntPtr),
        int Function(int, Pointer<Uint8>, int)
        // O_NONBLOCK and bounded64KiB writes cannot wait for the reader or call
        // Dart. Avoid a full FFI transition for every small FIFO write.
      >('write', isLeaf: true);
  static final close = _library
      .lookupFunction<Int32 Function(Int32), int Function(int)>('close');
  static final _malloc = _library
      .lookupFunction<
        Pointer<Uint8> Function(IntPtr),
        Pointer<Uint8> Function(int)
      >('malloc');
  static final _free = _library
      .lookupFunction<
        Void Function(Pointer<Uint8>),
        void Function(Pointer<Uint8>)
      >('free');
  static final _errno = _library
      .lookupFunction<Pointer<Int32> Function(), Pointer<Int32> Function()>(
        Platform.isMacOS || Platform.isIOS
            ? '__error'
            : Platform.isAndroid
            ? '__errno'
            : '__errno_location',
        isLeaf: true,
      );
  static int get error => _errno().value;
  static Pointer<Uint8> allocate(int count) {
    final result = _malloc(count);
    if (result == nullptr) throw OutOfMemoryError();
    return result;
  }

  static void release(Pointer<Uint8> pointer) {
    if (pointer != nullptr) _free(pointer);
  }

  static Never throwIo(String pipe, int code) => throw FileSystemException(
    'Video frame transfer failed.',
    pipe,
    OSError('', code),
  );
}
