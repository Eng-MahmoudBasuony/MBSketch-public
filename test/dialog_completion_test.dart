import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/design_system/presentation/dialog_completion.dart';

void main() {
  testWidgets(
    'Navigator disposal completes dialog ownership while push stays pending',
    (tester) async {
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(navigatorKey: navigator, home: const Scaffold()),
      );
      final route = DialogRoute<String>(
        context: navigator.currentContext!,
        builder: (_) => const AlertDialog(content: Text('Owned dialog')),
      );
      final popped = navigator.currentState!.push(route);
      var legacyAwaitFinished = false;
      popped.then((_) => legacyAwaitFinished = true);
      var ownedWaitFinished = false;
      final finished = waitForDialogCompletion(route, popped).then((value) {
        ownedWaitFinished = true;
        return value;
      });
      await tester.pumpAndSettle();
      expect(ownedWaitFinished, false);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      expect(
        legacyAwaitFinished,
        false,
        reason: 'The fixture must exercise disposal without completing Route.popped.',
      );
      expect(ownedWaitFinished, true);
      expect(await finished, isNull);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('normal dialog result waits for widget removal', (tester) async {
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(navigatorKey: navigator, home: const Scaffold()),
    );
    final route = DialogRoute<String>(
      context: navigator.currentContext!,
      builder: (_) => const AlertDialog(content: Text('Owned dialog')),
    );
    final popped = navigator.currentState!.push(route);
    var finished = false;
    final result = waitForDialogCompletion(route, popped).then((value) {
      finished = true;
      return value;
    });
    await tester.pumpAndSettle();
    navigator.currentState!.pop('accepted');
    await tester.pump();
    expect(finished, false);
    expect(find.text('Owned dialog'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(await result, 'accepted');
    expect(find.text('Owned dialog'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
