import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'support/async_test_driver.dart';

void main() {
  testWidgets('drives fake timers while real I/O can complete', (tester) async {
    var clockCompleted = false;
    final operation = Future<void>.delayed(const Duration(milliseconds: 30))
        .then((_) {
          clockCompleted = true;
          return 42;
        });
    expect(await pumpPendingOperation(tester, operation), 42);
    expect(clockCompleted, true);
    final real = tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 10));
      return 7;
    });
    expect(await real, 7);
  });
  testWidgets('propagates the original error and bounds unresolved work', (
    tester,
  ) async {
    final failure = StateError('original operation failure');
    await expectLater(
      pumpPendingOperation(tester, Future<int>.error(failure)),
      throwsA(same(failure)),
    );
    await expectLater(
      pumpPendingOperation(tester, Completer<int>().future, maxFrames: 2),
      throwsA(isA<TestFailure>()),
    );
  });
}
