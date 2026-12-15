import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/video_annotation/domain/contracts/video_document_access.dart';
import 'package:mbsketch/features/video_annotation/domain/contracts/video_document_persistence.dart';
import 'package:mbsketch/features/video_annotation/domain/contracts/video_media_access.dart';
import 'package:mbsketch/features/video_annotation/presentation/workspace/video_workspace_files.dart';
import 'package:mbsketch/features/video_annotation/presentation/workspace/video_workspace_import_cubit.dart';
import 'package:mbsketch/features/video_annotation/presentation/workspace/video_workspace_session.dart';
import 'package:mbsketch/features/video_annotation/domain/video_document_file.dart';

import 'video_document_test.dart' as fixture;
import 'video_import_test.dart' show Inspector;
import 'video_ink_plan_test.dart' as ink;
import 'video_playback_cubit_test.dart' show Player;
import 'video_workspace_session_test.dart' show SilentMixer;

class _Grant implements VideoFileGrant {
  @override
  String get path => '/video.mov';
  @override
  String get bookmark => 'opaque-source';
  @override
  Future<void> close() async {}
}

class _MediaAccess implements VideoMediaAccess {
  String? restoredBookmark;
  @override
  Future<VideoFileGrant?> chooseVideo() async => _Grant();
  @override
  Future<VideoFileGrant> restore(String bookmark) async {
    restoredBookmark = bookmark;
    return _Grant();
  }

  @override
  Future<void> close() async {}
}

class _PendingMediaAccess extends _MediaAccess {
  final picker = Completer<VideoFileGrant?>();
  bool closed = false;
  @override
  Future<VideoFileGrant> restore(String bookmark) async {
    final grant = await picker.future;
    if (grant == null) throw StateError('Source selection cancelled.');
    return grant;
  }

  @override
  Future<void> close() async {
    closed = true;
    if (!picker.isCompleted) picker.complete(null);
  }
}

class FileAccess implements VideoDocumentAccess {
  SavedVideoDocument? opened;
  final picker = Completer<String?>();
  final written = Completer<String>();
  final started = Completer<void>();
  final log = <String>[];
  VideoDocumentFile? file;
  bool closed = false;
  @override
  Future<String?> chooseDocument() async => '/opened.mbsketch-video';
  @override
  Future<String?> chooseDestination(String name) {
    log.add('choose');
    return picker.future;
  }

  @override
  Future<SavedVideoDocument> read(String path) async => opened!;
  @override
  Future<String> save(
    String path,
    VideoDocumentFile file, {
    String? expectedFingerprint,
  }) async {
    this.file = file;
    started.complete();
    final digest = await written.future;
    if (closed) throw StateError('File lease closed before write completed.');
    log.add('write');
    return digest;
  }

  @override
  Future<void> close() async {
    closed = true;
    log.add('access-close');
    if (!picker.isCompleted) picker.complete(null);
  }
}

Future<(VideoWorkspaceImportCubit, VideoWorkspaceFiles, FileAccess)>
readyFiles({FileAccess? fileAccess}) async {
  final inspector = Inspector();
  final importer = VideoWorkspaceImportCubit(
    access: _MediaAccess(),
    inspector: inspector,
    createWorkspace: (document) => VideoWorkspaceSession(
      document: document,
      player: Player(),
      mixer: SilentMixer(),
    ),
  );
  final access = fileAccess ?? FileAccess();
  final files = VideoWorkspaceFiles(importer: importer, access: access);
  final choosing = importer.choose();
  await Future<void>.delayed(Duration.zero);
  inspector.operations.single.completion.complete(fixture.source());
  await choosing;
  await Future<void>.delayed(Duration.zero);
  expect(files.state.save, isNotNull);
  return (importer, files, access);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('composition cancels source selection before awaiting a pending document open', () async {
    final media = _PendingMediaAccess(), access = FileAccess();
    access.opened = SavedVideoDocument(
      VideoDocumentFile(
        ink.fixture(),
        original: {
          'source': {'bookmark': 'saved-source'},
        },
      ),
      'saved-digest',
    );
    var creations = 0;
    final importer = VideoWorkspaceImportCubit(
      access: media,
      inspector: Inspector(),
      createWorkspace: (_) {
        creations++;
        throw StateError('Cancelled source must not construct a workspace.');
      },
    );
    final files = VideoWorkspaceFiles(importer: importer, access: access);
    final opening = files.open();
    await Future<void>.delayed(Duration.zero);
    expect(importer.state.phase, VideoWorkspaceImportPhase.choosing);
    await Future.wait([files.close(), importer.close()])
        .timeout(const Duration(seconds: 2));
    expect(await opening, isFalse);
    expect(media.closed, isTrue);
    expect(access.closed, isTrue);
    expect(creations, 0);
    expect(files.isClosed, isTrue);
    expect(importer.isClosed, isTrue);
  });

  test('open retains saved artwork, IDs and extensions without a blank-document history step', () async {
    final inspector = Inspector(),
        media = _MediaAccess(),
        access = FileAccess();
    final saved = ink.fixture();
    access.opened = SavedVideoDocument(
      VideoDocumentFile(
        saved,
        original: {
          'future': 'preserved',
          'source': {'bookmark': 'saved-scope', 'futureSource': 7},
        },
      ),
      'opened-digest',
    );
    final importer = VideoWorkspaceImportCubit(
      access: media,
      inspector: inspector,
      createWorkspace: (document) => VideoWorkspaceSession(
        document: document,
        player: Player(),
        mixer: SilentMixer(),
      ),
    );
    final files = VideoWorkspaceFiles(importer: importer, access: access);
    final opening = files.open();
    expect(await files.importVideo(), isFalse);
    await Future<void>.delayed(Duration.zero);
    inspector.operations.single.completion.complete(saved.source);
    expect(
      await opening,
      isTrue,
      reason: '${files.state.error}; ${importer.state.error}',
    );
    expect(media.restoredBookmark, 'saved-scope');
    final document = importer.state.workspace!.document;
    expect(document.state.document, same(saved));
    expect(document.state.revision, 0);
    expect(document.state.canUndo, isFalse);
    expect(files.state.save!.state.dirty, isFalse);
    final saving = files.save();
    await access.started.future;
    expect(access.file!.original['future'], 'preserved');
    expect(access.file!.original['source'], {
      'bookmark': 'opaque-source',
      'futureSource': 7,
    });
    access.written.complete('new-digest');
    expect(await saving, isTrue);
    await files.close();
    await importer.close();
  });
  test('file owner closes pending selection without committing or closing borrowed media', () async {
    final (importer, files, access) = await readyFiles();
    final choosing = files.save();
    await Future<void>.delayed(Duration.zero);
    expect(files.state.choosing, isTrue);
    await files.close();
    expect(await choosing, isFalse);
    expect(access.closed, isTrue);
    expect(importer.isClosed, isFalse);
    expect(importer.state.workspace!.document.state.revision, 0);
    await importer.close();
  });
  test('file owner retains source bookmark and waits for save before releasing its grant', () async {
    final (importer, files, access) = await readyFiles();
    final saving = files.save();
    access.picker.complete('/selected.mbsketch-video');
    await access.started.future;
    expect(await files.save(), isFalse);
    expect(access.file!.original['source'], {'bookmark': 'opaque-source'});
    final document = importer.state.workspace!.document;
    document.commit(document.state.document.copyWith(title: 'new edit'));
    final closing = files.close();
    await Future<void>.delayed(Duration.zero);
    expect(access.closed, isFalse);
    access.written.complete('digest');
    expect(await saving, isTrue);
    await closing;
    expect(access.log, ['choose', 'write', 'access-close']);
    expect(document.state.document.title, 'new edit');
    expect(document.isClosed, isFalse);
    await importer.close();
  });
}
