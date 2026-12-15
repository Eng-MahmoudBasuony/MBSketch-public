import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/video_annotation/domain/sessions/video_document_cubit.dart';
import 'package:mbsketch/features/video_annotation/domain/contracts/video_document_persistence.dart';
import 'package:mbsketch/features/video_annotation/presentation/workspace/video_save_cubit.dart';
import 'package:mbsketch/features/video_annotation/domain/video_document_file.dart';
import 'package:mbsketch/features/video_annotation/data/video_document_store.dart';

import 'video_document_test.dart' as fixture;
import 'video_workspace_import_test.dart' show movedSource;

class PendingStore implements VideoDocumentPersistence {
  final completion = Completer<String>();
  final started = Completer<void>();
  VideoDocumentFile? snapshot;
  String? expected;

  @override
  Future<String> save(
    String path,
    VideoDocumentFile file, {
    String? expectedFingerprint,
  }) {
    snapshot = file;
    expected = expectedFingerprint;
    started.complete();
    return completion.future;
  }

  @override
  Future<SavedVideoDocument> read(String path) => throw UnimplementedError();
}

void main() {
  test(
    'independent capture preserves extensions and never marks history saved',
    () async {
      final document = VideoDocumentCubit(fixture.document()),
          store = PendingStore();
      final owner = VideoSaveCubit(
        document: document,
        persistence: store,
        file: VideoDocumentFile(
          document.state.document,
          original: {'future': 'keep'},
        ),
      );
      document.commit(document.state.document.copyWith(title: 'Current title'));
      final revision = document.state.revision, state = owner.state;
      final captured = owner.capture();
      expect(captured.document, same(document.state.document));
      expect(captured.original['future'], 'keep');
      expect(owner.state, same(state));
      expect(owner.hasUnsavedChanges, isTrue);
      expect(store.started.isCompleted, isFalse);
      expect(document.state.revision, revision);
      document.undo();
      expect(captured.document.title, 'Current title');
      await owner.close();
      await document.close();
    },
  );
  test('relocated media begins dirty and persists its verified path without history', () async {
    final saved = fixture.document();
    final relocated = saved.copyWith(
      source: movedSource(saved.source, '/moved/video.mov'),
    );
    final document = VideoDocumentCubit(relocated), store = PendingStore();
    final save = VideoSaveCubit(
      document: document,
      persistence: store,
      file: VideoDocumentFile(saved),
      openedPath: '/opened.mbsketch-video',
      openedFingerprint: 'opened-digest',
    );
    expect(save.state.dirty, isTrue);
    expect(document.state.revision, 0);
    expect(document.state.canUndo, isFalse);
    final writing = save.save('/opened.mbsketch-video');
    await store.started.future;
    expect(store.snapshot!.document.source.path, '/moved/video.mov');
    expect(store.expected, 'opened-digest');
    store.completion.complete('updated-digest');
    expect(await writing, isTrue);
    expect(save.state.dirty, isFalse);
    expect(document.state.revision, 0);
    await save.close();
    await document.close();
  });

  test(
    'save captures metadata and snapshot; later edits stay dirty; Undo cleans',
    () async {
      final document = VideoDocumentCubit(fixture.document());
      final store = PendingStore();
      final save = VideoSaveCubit(
        document: document,
        persistence: store,
        file: VideoDocumentFile(
          document.state.document,
          original: {
            'futureExtension': {'opaqueBookmark': 'borrowed-grant'},
          },
        ),
      );
      final original = document.state.document;
      final write = save.save('/new.mbsketch-video');
      await store.started.future;
      expect(await save.save('/other.mbsketch-video'), isFalse);
      document.commit(original.copyWith(title: 'Edited during save'));
      store.completion.complete('digest');
      expect(await write, isTrue);
      expect(store.snapshot!.document, same(original));
      expect(store.snapshot!.original['futureExtension'], {
        'opaqueBookmark': 'borrowed-grant',
      });
      expect(save.state.dirty, isTrue);
      expect(save.state.path, '/new.mbsketch-video');
      document.undo();
      await Future<void>.delayed(Duration.zero);
      expect(save.state.dirty, isFalse);
      await save.close();
      expect(document.isClosed, isFalse);
      await document.close();
    },
  );

  test(
    'closing waits for atomic write and rejects further saves and late emits',
    () async {
      final document = VideoDocumentCubit(fixture.document());
      final store = PendingStore();
      final save = VideoSaveCubit(
        document: document,
        persistence: store,
        file: VideoDocumentFile(document.state.document),
      );
      final write = save.save('/new.mbsketch-video');
      await store.started.future;
      var closed = false;
      final closing = save.close().then((_) => closed = true);
      await Future<void>.delayed(Duration.zero);
      expect(closed, isFalse);
      expect(await save.save('/other.mbsketch-video'), isFalse);
      store.completion.complete('digest');
      expect(await write, isTrue);
      await closing;
      expect(save.isClosed, isTrue);
      await document.close();
    },
  );

  test(
    'real store supports repeated replacement; external edits remain intact',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'video-save-contract-',
      );
      final path = '${directory.path}/document.mbsketch-video';
      final store = VideoDocumentStore();
      final document = VideoDocumentCubit(fixture.document());
      final save = VideoSaveCubit(
        document: document,
        persistence: store,
        file: VideoDocumentFile(document.state.document),
      );
      try {
        expect(await save.save(path), isTrue);
        document.commit(document.state.document.copyWith(title: 'Second'));
        expect(await save.save(path), isTrue);
        expect((await store.read(path)).file.document.title, 'Second');
        await File(path).writeAsString('external-edit', flush: true);
        document.commit(document.state.document.copyWith(title: 'Third'));
        expect(await save.save(path), isFalse);
        expect(save.state.error, isA<StateError>());
        expect(save.hasUnsavedChanges, isTrue);
        expect(await File(path).readAsString(), 'external-edit');
        expect(directory.listSync().length, 1);
      } finally {
        await save.close();
        await document.close();
        await directory.delete(recursive: true);
      }
    },
  );

  test(
    'opened file keeps its expected digest and failed write keeps prior state',
    () async {
      final document = VideoDocumentCubit(fixture.document());
      final store = PendingStore();
      final save = VideoSaveCubit(
        document: document,
        persistence: store,
        file: VideoDocumentFile(document.state.document),
        openedPath: '/opened.mbsketch-video',
        openedFingerprint: 'opened-digest',
      );
      document.commit(document.state.document.copyWith(title: 'Changed'));
      final write = save.save('/opened.mbsketch-video');
      await store.started.future;
      expect(store.expected, 'opened-digest');
      store.completion.completeError(StateError('Destination removed'));
      expect(await write, isFalse);
      expect(save.state.path, '/opened.mbsketch-video');
      expect(save.state.saving, isFalse);
      expect(save.state.dirty, isTrue);
      await save.close();
      await document.close();
    },
  );
}
