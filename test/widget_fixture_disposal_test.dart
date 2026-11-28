import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/async_test_driver.dart';

void main() {
  testWidgets(
    'fixture disposal unmounts borrowers before closing fake-zone owner',
    (tester) async {
      final controller = StreamController<void>();
      await tester.pumpWidget(
        StreamBuilder<void>(
          stream: controller.stream,
          builder: (_, _) => const SizedBox(),
        ),
      );
      expect(controller.hasListener, true);
      var closed = false;
      await disposeWidgetFixture(tester, () async {
        expect(controller.hasListener, false);
        // The production-style close was created in the fake zone. Its pending
        // work needs fake callbacks while native I/O still requires real time.
        await Future<void>.delayed(const Duration(milliseconds: 10));
        await controller.close();
        closed = true;
      });
      expect(closed, true);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('fixture disposal retains the original owner failure', (
    tester,
  ) async {
    final failure = StateError('fixture close failed');
    await tester.pumpWidget(const SizedBox());
    Object? observed;
    try {
      await disposeWidgetFixture(tester, () async {
        await Future<void>.delayed(const Duration(milliseconds: 10));
        throw failure;
      });
    } catch (error) {
      observed = error;
    }
    expect(observed, same(failure));
    expect(tester.takeException(), isNull);
  });
}
