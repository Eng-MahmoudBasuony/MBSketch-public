import 'dart:io';

import 'package:mcp_dart/mcp_dart.dart';

import '../../../domain/editor_grant.dart';
import '../tool_registry.dart';

import 'http_requests.dart';

/// Owns the active protocol handshake, independently of the listening socket.
final class McpHttpSession {
  McpHttpSession(this._grant, this.url, this.onRead);
  final EditorGrant _grant;
  final Uri url;
  final void Function() onRead;
  McpServer? _server;
  StreamableHTTPServerTransport? _transport;
  bool _initializing = false;

  Future<void> handle(HttpRequest request, Map<String, dynamic> body) async {
    final headers = request.headers;
    if (_initializing) return await rejectRequest(request, 409);
    if (body['method'] == 'initialize') {
      if (headers.value('mcp-session-id') != null) {
        return await rejectRequest(request, 400);
      }
      return await _initialize(request, body);
    }
    final transport = _transport;
    if (transport == null ||
        headers.value('mcp-session-id') != transport.sessionId) {
      return await rejectRequest(request, 404);
    }
    await transport.handleRequest(request, body);
  }

  // A client restart opens a new MCP session even while the editor stays
  // open. Replace the previous transport only after a successful handshake.
  Future<void> _initialize(
    HttpRequest request,
    Map<String, dynamic> body,
  ) async {
    final desktop =
        request.headers.value('x-mbsketch-client') ==
        '${_grant.client.name}-stdio';
    final next = createEditorServer(_grant, onRead: desktop ? onRead : null);
    final transport = StreamableHTTPServerTransport(
      options: StreamableHTTPServerTransportOptions(
        enableJsonResponse: true,
        sessionIdGenerator: newGrantSecret,
        allowedHosts: {url.authority},
        allowedOrigins: {url.origin},
      ),
    );
    _initializing = true;
    try {
      await next.connect(transport);
      await transport.handleRequest(request, body);
      if (!_grant.active ||
          transport.sessionId == null ||
          request.response.statusCode != 200) {
        return;
      }
      final previous = _server;
      _server = next;
      _transport = transport;
      await previous?.close();
    } finally {
      _initializing = false;
      if (!identical(next, _server)) await next.close();
    }
  }

  Future<void> close() async {
    await _server?.close();
  }
}
