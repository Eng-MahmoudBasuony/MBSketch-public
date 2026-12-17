import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/automation/data/endpoint_io.dart';
import 'package:mbsketch/features/automation/domain/editor_grant.dart';
import 'package:mbsketch/features/automation/presentation/connection_cubit.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';

void main() {
  late EditorCubit editor;
  late ArtworkStore store;
  late ConnectionCubit connection;
  late HttpClient http;
  String? session;
  int sequence = 0;

  Future<({int status, Map body})> post(
    String method, {
    Map? params,
    String? origin,
    String? token,
    String? host,
    bool notification = false,
  }) async {
    final endpoint = connection.endpoint!;
    final request = await http.postUrl(endpoint.url);
    final headers = request.headers;
    headers.contentType = ContentType.json;
    headers.set('Accept', 'application/json, text/event-stream');
    if (token != '') {
      headers.set('Authorization', 'Bearer ${token ?? endpoint.token}');
    }
    if (host != null) headers.set('Host', host);
    if (origin != null) headers.set('Origin', origin);
    if (session != null) headers.set('Mcp-Session-Id', session!);
    request.write(
      jsonEncode({
        'jsonrpc': '2.0',
        if (!notification) 'id': ++sequence,
        'method': method,
        'params': ?params,
      }),
    );
    final response = await request.close().timeout(const Duration(seconds: 5));
    session ??= response.headers.value('mcp-session-id');
    final data = await utf8.decoder.bind(response).join();
    return (
      status: response.statusCode,
      body: data.isEmpty ? <String, dynamic>{} : jsonDecode(data) as Map,
    );
  }

  Future<void> initialize() async {
    final init = await post(
      'initialize',
      params: {
        'protocolVersion': '2025-11-25',
        'capabilities': {},
        'clientInfo': {'name': 'test', 'version': '1'},
      },
    );
    expect(init.status, 200, reason: init.body.toString());
    expect(session, isNotNull);
    expect(
      (await post('notifications/initialized', notification: true)).status,
      202,
    );
  }

  test(
    'reconnect replaces the old session and reads the new selection',
    () async {
      await connection.start();
      await initialize();
      final old = session;
      session = null;
      editor.selectScene(1);
      await initialize();
      expect(session != old, isTrue);
      final result = await post(
        'tools/call',
        params: {'name': 'get_editor_context', 'arguments': {}},
      );
      expect(
        result.body['result']['structuredContent']['activeSceneId'],
        'two',
      );
      session = old;
      expect((await post('tools/list')).status, 404);
    },
  );

  setUp(() async {
    session = null;
    http = HttpClient();
    store = ArtworkStore();
    editor = EditorCubit(
      store,
      project: DoodleProject(
        title: 'Private',
        scenes: [
          Scene(id: 'one'),
          Scene(
            id: 'two',
            graphics: [
              Graphic(
                id: 'g1',
                svg: '<svg width="8" height="8"><rect width="8" height="8"/></svg>',
              ),
            ],
          ),
        ],
      ),
    );
    await editor.rebuild();
    connection = ConnectionCubit(editor, LocalEditorEndpoint.bind);
  });
  tearDown(() async {
    http.close(force: true);
    await connection.close();
    await editor.close();
    store.dispose();
  });

  test(
    'default off, rejects untrusted requests and releases the port',
    () async {
      expect(connection.endpoint, isNull);
      await connection.start();
      final server = connection.endpoint!;
      expect(server.url.host, '127.0.0.1');
      expect((await post('ping', token: '')).status, 401);
      expect((await post('ping', token: 'invalid')).status, 401);
      expect((await post('ping', host: 'example.org')).status, 403);
      expect((await post('ping', origin: 'https://example.org')).status, 403);
      expect((await post('ping', params: {'x': 'x' * 65537})).status, 413);
      await connection.stop();
      final probe = await HttpServer.bind(
        InternetAddress.loopbackIPv4,
        server.url.port,
      );
      await probe.close(force: true);
      await connection.start();
      expect(connection.endpoint!.token != server.token, isTrue);
    },
  );

  test(
    'MCP discovery and reads reflect live selection without editing',
    () async {
      await connection.start();
      await initialize();
      final tools = (await post('tools/list')).body['result']['tools'] as List;
      expect(tools.single['name'], 'get_editor_context');
      expect(tools.single['annotations']['readOnlyHint'], true);
      Future<Map> read(Map args) async => (await post(
        'tools/call',
        params: {'name': 'get_editor_context', 'arguments': args},
      )).body;
      expect(
        (await read({}))['result']['structuredContent']['activeSceneId'],
        'one',
      );
      editor.selectScene(1);
      editor.select('g1');
      final before = editor.state;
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
      expect(editor.state, same(before));
      expect(editor.canUndo, false);
    },
  );

  test('reload invalidates immediately even if document IDs match', () async {
    final grant = EditorGrant(editor);
    await connection.start();
    editor.load(editor.state.project);
    expect(grant.read, throwsA(ReadFailure.revoked));
    await Future<void>.delayed(Duration.zero);
    expect(connection.endpoint, isNull);
  });

  test('stop during bind cannot publish a late server', () async {
    final gate = Completer<void>();
    final delayed = ConnectionCubit(editor, (grant) async {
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
    editor.load(
      DoodleProject(scenes: List.generate(33, (i) => Scene(id: 's$i'))),
    );
    await editor.rebuild();
    final grant = EditorGrant(editor);
    final page = grant.read();
    expect(page['scenes'], hasLength(32));
    final last = grant.read(cursor: page['nextCursor']);
    expect(last['snapshotId'], page['snapshotId']);
    expect(last['scenes'], hasLength(1));
    final cursor = grant.read()['nextCursor'];
    editor.selectScene(1);
    expect(() => grant.read(cursor: cursor), throwsA(ReadFailure.staleCursor));
  });
}
