import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/app/lifecycle/application_exit_review.dart';

void main() {
  test('workspace and primary reviews are ordered; a cancelled workspace stops exit', () async {
    final events = <String>[];
    final owner = ApplicationExitReview(
      primary: () async {
        events.add('drawing');
        return true;
      },
    );
    var accept = false;
    final release = owner.registerWorkspace(() async {
      events.add('video');
      return accept;
    });
    expect(await owner.request(), isFalse);
    expect(events, ['video']);
    events.clear();
    accept = true;
    expect(await owner.request(), isTrue);
    expect(events, ['video', 'drawing']);
    release();
    events.clear();
    expect(await owner.request(), isTrue);
    expect(events, ['drawing']);
    owner.close();
    expect(await owner.request(), isFalse);
  });
  test(
    'repeated requests and removed/replaced workspace reject stale decisions',
    () async {
      var primaryCalls = 0;
      final owner = ApplicationExitReview(
        primary: () async {
          primaryCalls++;
          return true;
        },
      );
      final decision = Completer<bool>();
      final release = owner.registerWorkspace(() => decision.future);
      final pending = owner.request();
      expect(await owner.request(), isFalse);
      expect(() => owner.registerWorkspace(() async => true), throwsStateError);
      release();
      final nextRelease = owner.registerWorkspace(() async => true);
      release(); // an old registration cannot remove a later workspace.
      decision.complete(true);
      expect(await pending, isFalse);
      expect(primaryCalls, 0);
      expect(await owner.request(), isTrue);
      expect(primaryCalls, 1);
      nextRelease();
      owner.close();
    },
  );
  test(
    'workspace added or coordinator disposed during primary review blocks exit',
    () async {
      final primary = Completer<bool>();
      final owner = ApplicationExitReview(primary: () => primary.future);
      final pending = owner.request();
      final release = owner.registerWorkspace(() async => true);
      primary.complete(true);
      expect(await pending, isFalse);
      release();
      final delayed = Completer<bool>();
      final closing = ApplicationExitReview(primary: () => delayed.future);
      final response = closing.request();
      closing.close();
      delayed.complete(true);
      expect(await response, isFalse);
      expect(
        () => closing.registerWorkspace(() async => true),
        throwsStateError,
      );
      owner.close();
    },
  );
}
