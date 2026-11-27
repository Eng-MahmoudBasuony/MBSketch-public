import 'package:flutter_test/flutter_test.dart';

/// Yield real I/O first, then drive Flutter's fake clock in the test zone.
/// Calling pump from inside runAsync can leave fake-zone continuations waiting
/// on the same real-zone callback that is awaiting them.
Future<void> pumpRealIoFrame(
  WidgetTester tester, {
  Duration frameDuration = const Duration(milliseconds: 10),
}) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 10)),
  );
  await tester.pump(frameDuration);
}

/// Observe errors immediately while pumping both real I/O and queued fake-zone
/// continuations. Never wait for a fake-zone future inside runAsync.
Future<T> pumpPendingOperation<T>(
  WidgetTester tester,
  Future<T> operation, {
  int maxFrames = 300,
}) async {
  var complete = false;
  T? result;
  Object? failure;
  StackTrace? failureStack;
  operation.then<void>(
    (value) {
      result = value;
      complete = true;
    },
    onError: (Object error, StackTrace stack) {
      failure = error;
      failureStack = stack;
      complete = true;
    },
  );
  for (var frame = 0; frame < maxFrames && !complete; frame++) {
    await pumpRealIoFrame(tester);
  }
  expect(
    complete,
    isTrue,
    reason: 'Async operation did not reach its bounded completion',
  );
  if (failure != null) Error.throwWithStackTrace(failure!, failureStack!);
  return result as T;
}
