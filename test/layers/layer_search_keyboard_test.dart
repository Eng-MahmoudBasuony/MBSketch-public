import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/layers/presentation/layer_panel/layers_workspace.dart';

import '../selected_geometry_workflow_test.dart' show SelectedGeometryFixture;

void main() {
  setUpAll(SelectedGeometryFixture.fonts);
  testWidgets('hardware Space in search does not start editor playback', (
    tester,
  ) async {
    final f = await SelectedGeometryFixture.open(tester);
    final search = find.descendant(
      of: find.byType(LayersWorkspace),
      matching: find.byWidgetPredicate(
        (w) => w is TextField && w.decoration?.hintText == 'Search elements…',
      ),
    );
    await tester.tap(search);
    await tester.enterText(search, 'Geometry');
    await f.settle();
    expect(f.window.playing, isFalse);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(f.window.playing, isFalse);
    expect(tester.takeException(), isNull);
  });
}
