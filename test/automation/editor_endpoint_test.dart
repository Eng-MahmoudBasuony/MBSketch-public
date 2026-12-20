import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/automation/data/endpoint_io.dart';
import 'package:mbsketch/features/automation/domain/editor_grant.dart';
import 'package:mbsketch/features/automation/presentation/connection_cubit.dart';

import 'endpoint_fixture.dart';

void main() {
  late EndpointFixture fixture;
  setUp(() async {
    fixture = EndpointFixture();
    await fixture.open();
  });
  tearDown(() => fixture.close());
  test(
    'reconnect replaces the old session and reads the new selection',
    () async {
      await fixture.connection.start();
      await fixture.initialize();
      final old = fixture.session;
      fixture.session = null;
      fixture.editor.selectScene(1);
      await fixture.initialize();
      expect(fixture.session != old, isTrue);
      final result = await fixture.post(
        'tools/call',
        params: {'name': 'get_editor_context', 'arguments': {}},
      );
      final context = result.body['result']['structuredContent'];
      expect(context['activeSceneId'], 'two');
      fixture.session = old;
      expect((await fixture.post('tools/list')).status, 404);
    },
  );

  test(
    'default off, rejects untrusted requests and releases the port',
    () async {
      expect(fixture.connection.endpoint, isNull);
      await fixture.connection.start();
      final server = fixture.connection.endpoint!;
      expect(server.url.host, '127.0.0.1');
      expect((await fixture.post('ping', token: '')).status, 401);
      expect((await fixture.post('ping', token: 'invalid')).status, 401);
      expect((await fixture.post('ping', host: 'example.org')).status, 403);
      expect(
        (await fixture.post('ping', origin: 'https://example.org')).status,
        403,
      );
      expect(
        (await fixture.post('ping', params: {'x': 'x' * 65537})).status,
        413,
      );
      await fixture.connection.stop();
      final port = server.url.port;
      final probe = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
      await probe.close(force: true);
      await fixture.connection.start();
      expect(fixture.connection.endpoint!.token != server.token, isTrue);
    },
  );

  test(
    'MCP discovery and reads reflect live selection without editing',
    () async {
      await fixture.connection.start();
      await fixture.initialize();
      await fixture.expectMetadataTools();
      Future<Map> read(Map args) async => (await fixture.post(
        'tools/call',
        params: {'name': 'get_editor_context', 'arguments': args},
      )).body;
      expect(
        (await read({}))['result']['structuredContent']['activeSceneId'],
        'one',
      );
      fixture.editor.selectScene(1);
      fixture.editor.select('g1');
      final before = fixture.editor.state;
      final result = (await read({}))['result']['structuredContent'];
      expect(result['selectedGraphicIds'], ['g1']);
      expect(result['sceneCount'], 2);
      expect(result['activeSceneNumber'], 2);
      expect(jsonEncode(result), isNot(contains('Private')));
      expect(jsonEncode(result), isNot(contains('<svg')));
      final invalid = await read({'extra': true});
      expect(
        invalid['error'] != null || invalid['result']['isError'] == true,
        isTrue,
      );
      expect(fixture.editor.state, same(before));
      expect(fixture.editor.canUndo, false);
    },
  );

  test('reload invalidates immediately even if document IDs match', () async {
    final grant = EditorGrant(fixture.editor);
    await fixture.connection.start();
    fixture.editor.load(fixture.editor.state.project);
    expect(grant.read, throwsA(ReadFailure.revoked));
    await Future<void>.delayed(Duration.zero);
    expect(fixture.connection.endpoint, isNull);
  });

  test('stop during bind cannot publish a late server', () async {
    final gate = Completer<void>();
    final delayed = ConnectionCubit(fixture.editor, (grant) async {
      await gate.future;
      return LocalEditorEndpoint.bind(grant);
    });
    final start = delayed.start();
    await delayed.stop();
    gate.complete();
    await start;
    expect(delayed.endpoint, isNull);
    await delayed.close();
  });

  test('pages expire after a scene change', () async {
    fixture.editor.load(
      DoodleProject(scenes: List.generate(33, (i) => Scene(id: 's$i'))),
    );
    await fixture.editor.rebuild();
    final grant = EditorGrant(fixture.editor);
    final page = grant.read();
    expect(page['scenes'], hasLength(32));
    final last = grant.read(cursor: page['nextCursor']);
    expect(last['snapshotId'], page['snapshotId']);
    expect(last['scenes'], hasLength(1));
    final cursor = grant.read()['nextCursor'];
    fixture.editor.selectScene(1);
    expect(() => grant.read(cursor: cursor), throwsA(ReadFailure.staleCursor));
  });
}
