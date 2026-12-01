import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/editor/presentation/editor_window/widgets/application_header.dart';

void main() {
  for (final direction in TextDirection.values) {
    for (final scale in [1.0, 1.5]) {
      for (final width in [400.0, 560.0, 1239.0, 1240.0, 1360.0]) {
        testWidgets(
          'header retains commands and fits $direction $width scale=$scale',
          (tester) async {
            await tester.binding.setSurfaceSize(Size(width, 800));
            addTearDown(() => tester.binding.setSurfaceSize(null));
            var saves = 0;
            final compact = width / scale < 1240;
            final actions = [
              HeaderAction(label: 'Undo', icon: Icons.undo, onPressed: null),
              HeaderAction(label: 'Redo', icon: Icons.redo, onPressed: null),
              HeaderAction(
                label: 'Save',
                icon: Icons.save,
                onPressed: () => saves++,
              ),
              HeaderAction(
                label: 'Preview',
                icon: Icons.play_arrow,
                onPressed: () {},
              ),
              HeaderAction(
                label: 'Export',
                icon: Icons.file_upload,
                onPressed: () {},
              ),
              HeaderAction(
                label: 'Project Settings',
                size: HeaderActionSize.wide,
                icon: Icons.tune,
                onPressed: () {},
              ),
              HeaderAction(
                label: 'Scene Settings',
                size: HeaderActionSize.wide,
                icon: Icons.settings,
                onPressed: () {},
              ),
            ];
            await tester.pumpWidget(
              MaterialApp(
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(textScaler: TextScaler.linear(scale)),
                  child: child!,
                ),
                home: Directionality(
                  textDirection: direction,
                  child: Scaffold(
                    body: Align(
                      alignment: Alignment.topCenter,
                      child: ApplicationHeader(
                        title: 'Long project title / مشروع طويل جدًا',
                        brandBuilder: (compact) => SizedBox(
                          width: compact ? 96 : 164,
                          child: const Text('MBSketch'),
                        ),
                        menuBuilder: (compact, width) => [
                          for (final label
                              in compact
                                  ? ['File', 'Edit', 'View', 'Tools']
                                  : [
                                      'File',
                                      'Edit',
                                      'View',
                                      'Scene',
                                      'Tools',
                                      'Help',
                                    ])
                            compact
                                ? IconButton(
                                    tooltip: label,
                                    onPressed: () {},
                                    icon: const Icon(Icons.menu),
                                  )
                                : TextButton(
                                    onPressed: () {},
                                    child: Text(label),
                                  ),
                        ],
                        actionGroups: [
                          actions.take(1).toList(),
                          actions.skip(1).toList(),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            final brand = tester.getCenter(find.text('MBSketch'));
            final file = tester.getCenter(
              compact ? find.byTooltip('File') : find.text('File'),
            );
            expect(
              direction == TextDirection.rtl
                  ? brand.dx > file.dx
                  : brand.dx < file.dx,
              isTrue,
            );
            if (compact) {
              await tester.tap(find.byTooltip('Header actions'));
              await tester.pumpAndSettle();
              expect(find.text('Undo'), findsOneWidget);
              final disabled = tester.widget<PopupMenuItem<HeaderAction>>(
                find.byWidgetPredicate(
                  (w) =>
                      w is PopupMenuItem<HeaderAction> &&
                      w.value?.label == 'Undo',
                ),
              );
              expect(disabled.enabled, isFalse);
            } else {
              expect(find.text('Scene Settings'), findsOneWidget);
              final disabled = tester.widget<TextButton>(
                find.widgetWithText(TextButton, 'Undo'),
              );
              expect(disabled.onPressed, isNull);
            }
            await tester.tap(find.text('Save'));
            await tester.pumpAndSettle();
            expect(saves, 1);
            expect(tester.takeException(), isNull);
          },
        );
      }
    }
  }
}
