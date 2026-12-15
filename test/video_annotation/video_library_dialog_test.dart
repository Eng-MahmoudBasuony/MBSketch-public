import '../support/async_test_driver.dart';

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/library/domain/sessions/library_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/drawing/presentation/drawing_canvas/drawing_surface.dart';
import 'package:mbsketch/features/video_annotation/presentation/workspace/video_workspace_session.dart';
import 'package:mbsketch/features/video_annotation/presentation/library/video_library_dialog.dart';

import '../library_cubit_test.dart' show MemoryLibrary;
import 'video_ink_plan_test.dart' as fixture;
import 'video_playback_cubit_test.dart' as fake;
import 'video_workspace_session_test.dart' show SilentMixer;

void main() {
  for (final direction in TextDirection.values) {
    for (final apply in [false, true]) {
      testWidgets(
        'library box preview ${apply ? 'applies once' : 'cancels cleanly'} in $direction',
        (tester) async {
          tester.view.physicalSize = const Size(980, 900);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          late VideoWorkspaceSession session;
          final original = fixture.fixture();
          late LibraryCubit library;
          await tester.runAsync(() async {
            session = VideoWorkspaceSession(
              document: original,
              player: fake.Player(),
              mixer: SilentMixer(),
            );
            await session.ready;
            library = LibraryCubit(MemoryLibrary());
            await library.load();
          });
          bool? result;
          await tester.pumpWidget(
            MaterialApp(
              home: Directionality(
                textDirection: direction,
                child: Builder(
                  builder: (context) => Scaffold(
                    body: TextButton(
                      onPressed: () => unawaited(
                        showVideoLibraryDialog(
                          context,
                          session: session,
                          library: library,
                          catalog: const [
                            {
                              'category': 'Shapes',
                              'name': 'Test library mark',
                              'asset': 'assets/library/shape-Rectangle.svg',
                            },
                          ],
                          readBuiltIn: (_) async => Graphic(
                            name: 'Inserted mark',
                            svg: original.annotations.single.graphic.svg,
                          ),
                          drawDuration: fixture.ms(500),
                        ).then((value) => result = value),
                      ),
                      child: const Text('Open library'),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.tap(find.text('Open library'));
          await tester.pumpAndSettle();
          // The shared catalog's SVG thumbnail uses a bundled valid asset, while
          // the injected reader verifies the independent chosen payload.
          await (() async {
            await tester.tap(find.text('Test library mark'));
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 100)),
            );
          })();
          await tester.pumpAndSettle();
          final surface = tester.getRect(find.byType(DrawingSurface));
          await tester.dragFrom(
            surface.topLeft + const Offset(20, 20),
            const Offset(150, 70),
          );
          await tester.pumpAndSettle();
          expect(session.document.state.revision, 0);
          await tester.tap(find.text(apply ? 'Add annotation' : 'Cancel'));
          await tester.pumpAndSettle();
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump();
          expect(result, apply);
          expect(session.document.state.revision, apply ? 1 : 0);
          if (apply) {
            expect(
              session.document.state.document.annotations.last.graphic.name,
              'Inserted mark',
            );
            session.document.undo();
          }
          expect(session.document.state.document, same(original));
          expect(library.isClosed, isFalse);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
          await disposeWidgetFixture(tester, () async {
            await library.close();
            await session.close();
          });
        },
      );
    }
  }
}
