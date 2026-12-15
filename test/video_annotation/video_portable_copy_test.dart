import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/media/export_cancellation.dart';
import 'package:mbsketch/features/video_annotation/domain/contracts/video_portable_copy_access.dart';
import 'package:mbsketch/features/video_annotation/presentation/portable_copy/video_portable_copy_cubit.dart';
import 'package:mbsketch/features/video_annotation/domain/video_document_file.dart';
import 'package:mbsketch/features/video_annotation/domain/video_package_name.dart';
import 'package:mbsketch/features/video_annotation/presentation/portable_copy/video_portable_copy_dialog.dart';

import 'video_document_test.dart' as fixture;

class CopyAccess implements VideoPortableCopyAccess {
  final started = Completer<void>();
  final result = Completer<String?>();
  VideoDocumentFile? captured;
  ExportCancellation? cancellation;
  void Function(int, int)? progress;
  @override
  Future<String?> savePortableCopy(
    VideoDocumentFile snapshot,
    String name, {
    required ExportCancellation cancellation,
    required void Function(int, int) onProgress,
  }) {
    captured = snapshot;
    this.cancellation = cancellation;
    progress = onProgress;
    started.complete();
    return result.future;
  }
}

void main() {
  test('folder names are components, Unicode safe and byte bounded', () {
    for (final name in ['Hosted', 'شرح الفيديو', 'a.b', 'α']) {
      expect(VideoPackageName.valid(name), isTrue);
    }
    for (final name in [
      '',
      ' ',
      '..',
      '.',
      '../escape',
      r'a\b',
      'a:b',
      'x\u0000y',
      'a.',
      'a ',
      'ع' * 101,
      'CON',
      'nul.txt',
      'LPT9',
      'COM1.mov',
    ]) {
      expect(VideoPackageName.valid(name), isFalse, reason: name);
    }
  });
  test('copy captures one immutable envelope; cancellation and late commit keep ownership', () async {
    final access = CopyAccess();
    final file = VideoDocumentFile(
      fixture.document(),
      original: {'future': 'keep'},
    );
    final owner = VideoPortableCopyCubit(access: access, snapshot: file);
    final work = owner.start('Hosted');
    await access.started.future;
    expect(access.captured, same(file));
    expect(() => owner.start('duplicate'), throwsStateError);
    access.progress!(20, 100);
    expect(owner.state.copied, 20);
    owner.cancel();
    expect(access.cancellation!.cancelled, isTrue);
    access.progress!(80, 100);
    expect(owner.state.copied, 20);
    // Publication already won; a late cancel must not hide an existing copy.
    access.result.complete('/copy');
    await work;
    expect(owner.state.phase, VideoPortableCopyPhase.succeeded);
    expect(owner.state.path, '/copy');
    expect(file.original['future'], 'keep');
    await owner.close();
  });
  test(
    'close cancels and waits for the borrowed copy without disposing access',
    () async {
      final access = CopyAccess();
      final owner = VideoPortableCopyCubit(
        access: access,
        snapshot: VideoDocumentFile(fixture.document()),
      );
      final work = owner.start('Hosted');
      await access.started.future;
      var closed = false;
      final close = owner.close().then((_) => closed = true);
      await Future<void>.delayed(Duration.zero);
      expect(closed, isFalse);
      expect(access.cancellation!.cancelled, isTrue);
      access.result.completeError(ExportCancelled());
      await work;
      await close;
      expect(owner.isClosed, isTrue);
    },
  );
  for (final direction in TextDirection.values) {
    testWidgets(
      'portable modal validates, shows progress and cancellation in $direction',
      (tester) async {
        final access = CopyAccess();
        final owner = VideoPortableCopyCubit(
          access: access,
          snapshot: VideoDocumentFile(fixture.document()),
        );
        final navigator = GlobalKey<NavigatorState>();
        await tester.pumpWidget(
          MaterialApp(
            navigatorKey: navigator,
            home: const Scaffold(body: Text('Home')),
          ),
        );
        unawaited(
          showDialog<void>(
            context: navigator.currentContext!,
            barrierDismissible: false,
            builder: (_) => Directionality(
              textDirection: direction,
              child: VideoPortableCopyDialog(owner: owner),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextFormField), '../bad');
        await tester.tap(find.text('Choose folder and save copy'));
        await tester.pump();
        expect(access.started.isCompleted, isFalse);
        expect(
          find.text(
            'Use a short folder name without slashes or reserved characters.',
          ),
          findsOneWidget,
        );
        await tester.enterText(find.byType(TextFormField), 'Hosted');
        await tester.tap(find.text('Choose folder and save copy'));
        await tester.pump(const Duration(milliseconds: 20));
        expect(access.started.isCompleted, isTrue);
        access.progress!(50, 100);
        await tester.pump();
        expect(find.byType(LinearProgressIndicator), findsOneWidget);
        navigator.currentState!.maybePop();
        await tester.pump();
        expect(find.text('Save portable copy'), findsOneWidget);
        await tester.tap(find.text('Cancel'));
        await tester.pump();
        expect(access.cancellation!.cancelled, isTrue);
        access.result.completeError(ExportCancelled());
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 20));
        expect(find.text('Copy cancelled.'), findsOneWidget);
        await tester.tap(find.text('Close'));
        await tester.pumpAndSettle();
        await owner.close();
      },
    );
  }
}
