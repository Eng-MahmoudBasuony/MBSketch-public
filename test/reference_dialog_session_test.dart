import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/reference_studio/domain/reference_document.dart';
import 'package:mbsketch/features/reference_studio/domain/sessions/reference_cubit.dart';
import 'package:mbsketch/features/reference_studio/presentation/reference_editor/reference_dialog.dart';
import 'package:mbsketch/features/reference_studio/presentation/reference_editor/widgets/reference_svg_preview.dart';

import 'reference_studio_test.dart' show FakeImages, MemoryReferenceRepository;
import 'script_studio_test.dart' show FakeStudioAi;

void main() {
  testWidgets(
    'SVG preview follows the board and region together across reselection',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final planner = FakeStudioAi();
      addTearDown(planner.close);
      final cubit = _PreparingSession(
        ReferenceDocument(
          boards: [
            for (final id in ['A', 'B'])
              ReferenceBoard(
                id: id,
                title: id,
                prompt: id,
                approved: true,
                parts: const [
                  ReferencePart(
                    id: 'shared',
                    name: 'part',
                    crop: Rect.fromLTWH(0, 0, 1, 1),
                    svg: '<svg width="10" height="10"><path d="M0 0H10V10H0Z" fill="black"/></svg>',
                  ),
                ],
              ),
          ],
        ),
        planner,
      );
      addTearDown(cubit.close);
      await tester.pumpWidget(
        MaterialApp(
          home: ReferenceDialog(cubit: cubit, canvas: const Size(960, 540)),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> tap(Finder finder) async {
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      await tap(find.byIcon(Icons.tune));
      await tap(find.byIcon(Icons.preview));
      expect(find.byType(ReferenceSvgPreview), findsOneWidget);
      await tap(find.text('1. A'));
      expect(find.byType(ReferenceSvgPreview), findsOneWidget);
      await tap(find.text('2. B'));
      expect(find.byType(ReferenceSvgPreview), findsNothing);
      await tap(find.text('1. A'));
      expect(find.byType(ReferenceSvgPreview), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('an old preparation cannot close the replacement workspace', (
    tester,
  ) async {
    final planner = FakeStudioAi();
    addTearDown(planner.close);
    final first = _PreparingSession(
      ReferenceDocument(
        boards: [ReferenceBoard(title: 'A', prompt: 'A', approved: true)],
      ),
      planner,
    );
    final second = _PreparingSession(
      ReferenceDocument(script: 'keep this draft'),
      planner,
    );
    addTearDown(first.close);
    addTearDown(second.close);

    Future<void> show(ReferenceCubit cubit) async {
      await tester.pumpWidget(
        MaterialApp(
          home: ReferenceDialog(cubit: cubit, canvas: const Size(960, 540)),
        ),
      );
      await tester.pumpAndSettle();
    }

    await show(first);
    final prepare = find.byIcon(Icons.playlist_add_check);
    await tester.ensureVisible(prepare);
    await tester.tap(prepare);
    expect(first.preparations, 1);
    await show(second);
    first.pending.complete([Scene(name: 'obsolete')]);
    await tester.pumpAndSettle();
    expect(find.text('keep this draft'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'a replacement session restores its own draft and ignores late Script Studio results',
    (tester) async {
      ReferenceCubit session(String id, int count) {
        final planner = FakeStudioAi();
        addTearDown(planner.close);
        final cubit = ReferenceCubit(
          projectId: id,
          repository: MemoryReferenceRepository()
            ..doc = ReferenceDocument(script: id, requestedSceneCount: count),
          images: FakeImages(Uint8List(0)),
          planner: planner,
          model: 'test',
        );
        addTearDown(cubit.close);
        return cubit;
      }

      final first = session('first', 2);
      final second = session('second', 3);
      final response = Completer<List<Scene>?>();
      var opened = false;
      Future<void> show(ReferenceCubit cubit) async {
        await tester.pumpWidget(
          MaterialApp(
            home: ReferenceDialog(
              cubit: cubit,
              canvas: const Size(960, 540),
              onOpenScriptStudio: () {
                opened = true;
                return response.future;
              },
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      final field = find.byType(TextField).first;
      String draft() => tester.widget<TextField>(field).controller!.text;
      await show(first);
      expect(draft(), 'first');
      await tester.enterText(field, 'local edits');
      await show(first);
      expect(draft(), 'local edits');
      await tester.tap(find.byIcon(Icons.article_outlined));
      await tester.pump();
      expect(opened, isTrue);
      await show(second);
      response.complete([Scene(name: 'obsolete')]);
      await tester.pumpAndSettle();
      expect(draft(), 'second');
      expect(
        find.byKey(const ValueKey('reference-scene-count-3')),
        findsOneWidget,
      );
      expect(first.isClosed, isFalse);
      expect(second.isClosed, isFalse);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
}

class _PreparingSession extends ReferenceCubit {
  _PreparingSession(ReferenceDocument document, FakeStudioAi planner)
    : super(
        projectId: 'preparing',
        repository: MemoryReferenceRepository()..doc = document,
        images: FakeImages(Uint8List(0)),
        planner: planner,
        model: 'test',
      );
  final pending = Completer<List<Scene>?>();
  int preparations = 0;
  @override
  Future<List<Scene>?> prepareScenes(
    Size canvas, {
    bool separateElements = false,
    Future<void> Function(ReferenceBoard)? onPreparedBoard,
  }) {
    preparations++;
    return pending.future;
  }
}
