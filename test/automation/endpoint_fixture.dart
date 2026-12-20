import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/automation/data/endpoint_io.dart';
import 'package:mbsketch/features/automation/presentation/connection_cubit.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';

class EndpointFixture {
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
    expect(
      init.body['result']['instructions'],
      contains('get_creation_workflow'),
    );
    expect(session, isNotNull);
    expect(
      (await post('notifications/initialized', notification: true)).status,
      202,
    );
  }

  Future<void> open() async {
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
  }

  Future<void> close() async {
    http.close(force: true);
    await connection.close();
    await editor.close();
    store.dispose();
  }

  Future<void> expectMetadataTools() async {
    final tools = (await post('tools/list')).body['result']['tools'] as List;
    expect(
      tools.map((t) => t['name']),
      unorderedEquals([
        'get_editor_context',
        'get_creation_workflow',
        'list_drawing_styles',
        'preview_drawing_style',
      ]),
    );
    expect(
      tools.map((t) => t['annotations']['readOnlyHint']),
      everyElement(true),
    );
  }
}
