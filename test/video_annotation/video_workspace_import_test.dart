import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/video_annotation/presentation/workspace/video_workspace_route.dart';
import 'package:mbsketch/features/video_annotation/presentation/workspace/video_workspace_page.dart';
import 'package:mbsketch/features/video_annotation/domain/contracts/video_media_access.dart';
import 'package:mbsketch/features/video_annotation/presentation/workspace/video_workspace_import_cubit.dart';
import 'package:mbsketch/features/video_annotation/presentation/workspace/video_workspace_session.dart';
import 'package:mbsketch/features/video_annotation/domain/video_source.dart';
import 'package:mbsketch/features/video_annotation/data/video_document_codec.dart';

import 'video_document_test.dart' as fixture;
import 'video_import_test.dart' show Inspector;
import 'video_ink_plan_test.dart' as ink;
import 'video_playback_cubit_test.dart' show Player;
import 'video_workspace_session_test.dart' show SilentMixer;

class _Grant implements VideoFileGrant {
  _Grant(this.log, {this.path = '/video.mov'});
  final List<String> log;
  bool closed = false;
  @override
  final String path;
  @override
  String get bookmark => 'opaque-test-bookmark';
  @override
  Future<void> close() async {
    if (!closed) {
      closed = true;
      log.add('grant');
    }
  }
}

class _Access implements VideoMediaAccess {
  _Access(this.log);
  final List<String> log;
  final pick = Completer<VideoFileGrant?>();
  bool closed = false;
  @override
  Future<VideoFileGrant?> chooseVideo() => pick.future;
  @override
  Future<VideoFileGrant> restore(String bookmark) => throw UnimplementedError();
  @override
  Future<void> close() async {
    closed = true;
    log.add('access');
    if (!pick.isCompleted) pick.complete(null);
  }
}

class _Player extends Player {
  _Player(this.log);
  final List<String> log;
  @override
  Future<void> close() async {
    log.add('player');
    await super.close();
  }
}

Future<void> turn() => Future<void>.delayed(Duration.zero);
VideoSource movedSource(VideoSource source, String path) => VideoSource(
  path: path,
  fingerprint: source.fingerprint,
  width: source.width,
  height: source.height,
  duration: source.duration,
  frameTimes: source.frameTimes,
  frameTicks: source.frameTicks,
  firstPresentationTime: source.firstPresentationTime,
  hasAudio: source.hasAudio,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('closing an empty workspace releases its importer exactly once', (
    tester,
  ) async {
    final log = <String>[];
    final importer = VideoWorkspaceImportCubit(
      access: _Access(log),
      inspector: Inspector(),
      createWorkspace: (_) => throw StateError('No media was selected'),
    );
    await tester.pumpWidget(const MaterialApp(home: Scaffold()));
    final closed = showVideoWorkspacePage(
      tester.element(find.byType(Scaffold)),
      importer: importer,
      createReview: (_, _) => throw StateError('No review was requested'),
    );
    await tester.pumpAndSettle();
    expect(find.byType(VideoWorkspacePage), findsOneWidget);
    expect(importer.isClosed, isFalse);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await closed;
    expect(find.byType(VideoWorkspacePage), findsNothing);
    expect(importer.isClosed, isTrue);
    expect(log, ['access']);
  });

  test(
    'relink rejects a different video before workspace or history creation',
    () async {
      final log = <String>[], inspector = Inspector();
      final access = _Access(log), grant = _Grant(log);
      var creations = 0;
      final importer = VideoWorkspaceImportCubit(
        access: access,
        inspector: inspector,
        createWorkspace: (_) {
          creations++;
          throw StateError('Mismatched source must never create a workspace.');
        },
      );
      final opening = importer.openSaved(
        fixture.document(),
        chooseReplacement: true,
      );
      access.pick.complete(grant);
      await turn();
      inspector.operations.single.completion.complete(
        fixture.source(fingerprint: 'different-video'),
      );
      await opening;
      expect(importer.state.phase, VideoWorkspaceImportPhase.failed);
      expect(importer.state.error, isA<StateError>());
      expect(importer.state.workspace, isNull);
      expect(creations, 0);
      expect(grant.closed, isTrue);
      await importer.close();
    },
  );

  test('relink of the same content preserves annotations and only updates source path', () async {
    final log = <String>[], inspector = Inspector();
    final access = _Access(log), grant = _Grant(log, path: '/moved/video.mov');
    final saved = ink.fixture();
    final importer = VideoWorkspaceImportCubit(
      access: access,
      inspector: inspector,
      createWorkspace: (document) => VideoWorkspaceSession(
        document: document,
        player: Player(),
        mixer: SilentMixer(),
      ),
    );
    final opening = importer.openSaved(saved, chooseReplacement: true);
    access.pick.complete(grant);
    await turn();
    inspector.operations.single.completion.complete(
      movedSource(saved.source, grant.path),
    );
    await opening;
    expect(importer.state.phase, VideoWorkspaceImportPhase.ready);
    final document = importer.state.workspace!.document;
    expect(document.state.document.source.path, grant.path);
    expect(document.state.document.source.sameContent(saved.source), isTrue);
    expect(document.state.document.id, saved.id);
    // Isolate transfer creates equivalent immutable values, not object identity.
    expect(
      VideoDocumentCodec().toJson(VideoDocumentFile(document.state.document)),
      VideoDocumentCodec().toJson(
        VideoDocumentFile(
          saved.copyWith(source: movedSource(saved.source, grant.path)),
        ),
      ),
    );
    expect(document.state.revision, 0);
    expect(document.state.canUndo, isFalse);
    await importer.close();
    expect(grant.closed, isTrue);
  });

  test('chosen source owns grant until native workspace closes; ready document cannot be replaced', () async {
    final log = <String>[], inspector = Inspector();
    final access = _Access(log), grant = _Grant(log), player = _Player(log);
    final importer = VideoWorkspaceImportCubit(
      access: access,
      inspector: inspector,
      createWorkspace: (document) => VideoWorkspaceSession(
        document: document,
        player: player,
        mixer: SilentMixer(),
      ),
    );
    final choosing = importer.choose();
    access.pick.complete(grant);
    await turn();
    inspector.operations.single.completion.complete(fixture.source());
    await choosing;
    expect(importer.state.phase, VideoWorkspaceImportPhase.ready);
    final workspace = importer.state.workspace;
    expect(grant.closed, isFalse);
    expect(importer.sourceBookmark, grant.bookmark);
    await importer.choose();
    expect(importer.state.workspace, same(workspace));
    final closing = importer.close();
    expect(importer.close(), same(closing));
    await closing;
    expect(log.indexOf('player'), lessThan(log.indexOf('access')));
    expect(log.indexOf('player'), lessThan(log.indexOf('grant')));
    expect(workspace!.document.isClosed, isTrue);
    expect(access.closed, isTrue);
  });
  test('closing during inspection cancels own operation and never creates a stale workspace', () async {
    final log = <String>[], inspector = Inspector();
    final access = _Access(log), grant = _Grant(log);
    var creations = 0;
    final importer = VideoWorkspaceImportCubit(
      access: access,
      inspector: inspector,
      createWorkspace: (_) {
        creations++;
        throw StateError('Must not create stale workspace.');
      },
    );
    final choosing = importer.choose();
    access.pick.complete(grant);
    await turn();
    final closing = importer.close();
    await turn();
    expect(inspector.operations.single.cancellations, 1);
    inspector.operations.single.completion.complete(fixture.source());
    await choosing;
    await closing;
    expect(creations, 0);
    expect(grant.closed, isTrue);
    expect(importer.isClosed, isTrue);
  });
  test('closing pending picker and failed factory release ownership without history or leaked grants', () async {
    final log = <String>[], inspector = Inspector();
    final pendingAccess = _Access(log);
    final pending = VideoWorkspaceImportCubit(
      access: pendingAccess,
      inspector: inspector,
      createWorkspace: (_) => throw StateError('No video selected.'),
    );
    final choosing = pending.choose();
    await pending.close();
    await choosing;
    expect(pendingAccess.closed, isTrue);
    final access = _Access(log), grant = _Grant(log);
    final failed = VideoWorkspaceImportCubit(
      access: access,
      inspector: inspector,
      createWorkspace: (_) => throw StateError('Factory failure.'),
    );
    final importing = failed.choose();
    access.pick.complete(grant);
    await turn();
    inspector.operations.single.completion.complete(fixture.source());
    await importing;
    expect(failed.state.phase, VideoWorkspaceImportPhase.failed);
    expect(failed.state.cleanupError, isNull);
    expect(grant.closed, isTrue);
    await failed.close();
  });
}
