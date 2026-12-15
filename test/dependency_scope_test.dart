import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/app/di/injection_container.dart';

void main() {
  test('an open route keeps its dependencies until dismissal', () async {
    final result = Completer<int>();
    final calls = <String>[];
    final route = DependencyScope.run((scope) async {
      scope.onClose(() => calls.add('engine'));
      scope.onClose(() async {
        await Future<void>.delayed(Duration.zero);
        calls.add('draft');
      });
      return result.future;
    });
    await Future<void>.delayed(Duration.zero);
    expect(calls, isEmpty);
    result.complete(42);
    expect(await route, 42);
    expect(calls, ['draft', 'engine']);
  });

  test(
    'partial setup failure only releases resources already acquired',
    () async {
      final failure = StateError('setup');
      var releases = 0;
      final result = DependencyScope.run<void>((scope) async {
        scope.onClose(() {
          releases++;
        });
        throw failure;
      });
      await expectLater(result, throwsA(same(failure)));
      expect(releases, 1);
    },
  );

  test('failed cancellation still closes the draft and the session', () async {
    final calls = <String>[];
    final failure = StateError('cancel');
    final result = DependencyScope.run<void>((scope) async {
      scope.onClose(() => calls.add('session'));
      scope.onClose(() {
        calls.add('draft');
        throw StateError('close');
      });
      scope.onClose(() async {
        calls.add('cancel');
        throw failure;
      });
    });
    await expectLater(result, throwsA(same(failure)));
    expect(calls, ['cancel', 'draft', 'session']);
  });

  test('a second route has independent ownership', () async {
    final calls = <String>[];
    late DependencyScope disposed;
    await DependencyScope.run((first) async {
      first.onClose(() => calls.add('first'));
      await DependencyScope.run((second) async {
        disposed = second;
        second.onClose(() => calls.add('second'));
      });
      expect(calls, ['second']);
      expect(() => disposed.onClose(() {}), throwsStateError);
    });
    expect(calls, ['second', 'first']);
  });
}
