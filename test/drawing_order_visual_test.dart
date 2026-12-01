import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/drawing_order/presentation/order_editor/drawing_order_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';

import 'library_sidebar_workflow_test.dart';

void main() {
  setUpAll(LibrarySidebarFixture.fonts);
  for (final locale in ['en', 'ar']) {
    for (final dark in [false, true]) {
      for (final width in [560.0, 1360.0]) {
        for (final scale in [1.0, 1.5]) {
          testWidgets(
            'drawing order actual responsive $locale $dark $width $scale',
            (tester) async {
              final key = GlobalKey();
              final f = await LibrarySidebarFixture.open(
                tester,
                locale: locale,
                width: width,
                theme: dark ? ThemeMode.dark : ThemeMode.light,
                textScale: scale,
                captureKey: key,
              );
              if (width < 1100) {
                f.window.scaffoldKey.currentState.closeDrawer();
                await f.settle();
              }
              f.editor.load(
                DoodleProject(
                  scenes: [
                    Scene(
                      graphics: [
                        for (var i = 0; i < 6; i++)
                          Graphic(
                            id: 'g$i',
                            name: 'عنصر element $i',
                            svg: librarySidebarSvg,
                            x: 40 + (i % 3) * 260,
                            y: 40 + (i ~/ 3) * 160,
                            width: 120,
                            height: 70,
                            groupId: i == 1 || i == 4 ? 'pair' : null,
                          ),
                      ],
                    ),
                  ],
                ),
              );
              await f.until(() => !f.editor.state.busy);
              await f.settle();
              final project = f.editor.state.project, art = f.window.art;
              f.window.beginDrawingOrder(DrawingOrderScope.scene);
              await f.settle();
              f.window.drawingOrder.choose('g4');
              f.window.drawingOrder.choose('g5');
              await f.settle();
              expect(tester.takeException(), isNull);
              expect(f.editor.state.project, same(project));
              expect(f.window.art, same(art));
              final output = Platform.environment['DRAWING_ORDER_CAPTURE_DIR'];
              if (output != null) {
                await tester.runAsync(() async {
                  final boundary =
                      key.currentContext!.findRenderObject()
                          as RenderRepaintBoundary;
                  final image = await boundary.toImage(pixelRatio: 1);
                  try {
                    final data = await image.toByteData(
                      format: ui.ImageByteFormat.png,
                    );
                    final dir = Directory(output);
                    await dir.create(recursive: true);
                    await File(
                      '${dir.path}/$locale-${dark ? 'dark' : 'light'}-${width.toInt()}-$scale.png',
                    ).writeAsBytes(data!.buffer.asUint8List());
                  } finally {
                    image.dispose();
                  }
                });
              }
              f.window.cancelDrawingOrder();
              await f.settle();
              expect(f.editor.state.project, same(project));
            },
          );
        }
      }
    }
  }
}
