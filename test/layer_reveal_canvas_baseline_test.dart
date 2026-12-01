import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/drawing/presentation/drawing_canvas/drawing_surface.dart';
import 'package:mbsketch/features/layers/presentation/layer_panel/widgets/layer_header.dart';

import 'library_sidebar_workflow_test.dart';

void main() {
  setUpAll(LibrarySidebarFixture.fonts);
  for (final locale in ['en', 'ar']) {
    testWidgets('canvas reveal regression baseline $locale', (tester) async {
      final f = await LibrarySidebarFixture.open(tester, locale: locale);
      f.editor.load(
        DoodleProject(
          title: 'Temporary layer QA',
          scenes: [
            Scene(
              id: 'scene',
              graphics: [
                for (var i = 0; i < 120; i++)
                  Graphic(
                    id: 'g$i',
                    name: 'Layer $i عنصر',
                    svg: librarySidebarSvg,
                    x: i == 0 ? 40 : 700,
                    y: i == 0 ? 40 : 300,
                    width: 80,
                    height: 40,
                    groupId: i < 2 ? 'pair' : null,
                  ),
              ],
            ),
            Scene(id: 'other'),
          ],
        ),
      );
      await f.until(() => !f.editor.state.busy);
      await f.settle();
      final surface = find.byType(DrawingSurface);
      final fit = tester.widget<DrawingSurface>(surface).fit;
      final box = tester.renderObject<RenderBox>(surface);
      await tester.tapAt(box.localToGlobal(const Offset(70, 60) * fit));
      await f.settle();
      for (var i = 0; i < 70; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      await f.settle();
      await f.settle();
      expect(f.editor.state.selection, {'g0', 'g1'});
      final header = find.byWidgetPredicate(
        (w) => w is LayerHeader && w.graphic.id == 'g0',
      );
      expect(header, findsOneWidget);
      final listRect = tester.getRect(find.byType(ReorderableListView));
      final rect = tester.getRect(header);
      expect(rect.top, greaterThanOrEqualTo(listRect.top - 1));
      expect(rect.bottom, lessThanOrEqualTo(listRect.bottom + 1));
    });
  }
}
