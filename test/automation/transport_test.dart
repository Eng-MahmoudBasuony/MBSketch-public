import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/automation/data/endpoint_io.dart';
import 'package:mbsketch/features/automation/domain/editor_grant.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';

void main() {
  late LocalEditorEndpoint endpoint;
  late HttpClient client;

  setUp(() async {
    final store = ArtworkStore();
    addTearDown(store.dispose);
    final editor = EditorCubit(store);
    addTearDown(editor.close);
    endpoint = await LocalEditorEndpoint.bind(EditorGrant(editor));
    addTearDown(endpoint.close);
    client = HttpClient();
    addTearDown(() => client.close(force: true));
  });

  Future<HttpClientResponse> send(
    String data, {
    String method = 'POST',
    Uri? url,
    String? session,
  }) async {
    final request = await client.openUrl(method, url ?? endpoint.url);
    request.headers
      ..contentType = ContentType.json
      ..set('Accept', 'application/json, text/event-stream')
      ..set('Authorization', 'Bearer ${endpoint.token}');
    if (session != null) request.headers.set('Mcp-Session-Id', session);
    if (data.isNotEmpty) request.write(data);
    final response = await request.close().timeout(const Duration(seconds: 5));
    final body = await utf8.decoder.bind(response).join();
    expect(body, isNot(contains(endpoint.token)));
    expect(response.headers.value('cache-control'), 'no-store');
    return response;
  }

  test('only accepts POST on the exact MCP path', () async {
    final get = await send('', method: 'GET');
    expect(get.statusCode, 405);
    expect(get.headers.value('allow'), 'POST');
    expect(
      (await send('{}', url: endpoint.url.resolve('/other'))).statusCode,
      404,
    );
    expect(
      (await send('{}', url: endpoint.url.replace(query: 'debug'))).statusCode,
      404,
    );
  });

  test('malformed requests and invalid initialization preserve the current session', () async {
    final initialize = jsonEncode({
      'jsonrpc': '2.0',
      'id': 1,
      'method': 'initialize',
      'params': {
        'protocolVersion': '2025-11-25',
        'capabilities': {},
        'clientInfo': {'name': 'test', 'version': '1'},
      },
    });
    final start = await send(initialize);
    expect(start.statusCode, 200);
    final session = start.headers.value('mcp-session-id')!;
    final ready = await send(
      '{"jsonrpc":"2.0","method":"notifications/initialized"}',
      session: session,
    );
    expect(ready.statusCode, 202);
    for (final data in ['[1]', '{broken', initialize]) {
      expect((await send(data, session: session)).statusCode, 400);
    }
    const list = '{"jsonrpc":"2.0","id":2,"method":"tools/list"}';
    expect((await send(list)).statusCode, 404);
    expect((await send(list, session: session)).statusCode, 200);
  });
}
