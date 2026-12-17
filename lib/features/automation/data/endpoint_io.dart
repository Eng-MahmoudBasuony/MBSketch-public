import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:mcp_dart/mcp_dart.dart';

import '../domain/editor_grant.dart';
import 'context_tool.dart';
import 'desktop_socket.dart';

bool get supportsEditorMcp => Platform.isMacOS;

Future<EditorEndpoint> bindEditorMcp(EditorGrant grant) async {
  if (!supportsEditorMcp) throw UnsupportedError('macOS only');
  return LocalEditorEndpoint.bind(grant, desktop: true);
}

final class LocalEditorEndpoint implements EditorEndpoint, DesktopActivity {
  LocalEditorEndpoint._(this._http, this._grant)
    : url = Uri.http('127.0.0.1:${_http.port}', '/mcp');

  final HttpServer _http;
  final EditorGrant _grant;
  @override
  final Uri url;
  @override
  final String token = newGrantSecret();
  McpServer? _server;
  StreamableHTTPServerTransport? _transport;
  bool _initializing = false;
  final _window = Stopwatch()..start();
  int _requests = 0;
  static const requestsPerSecond = 30;
  static const maxBody = 64 * 1024;
  static const maxParallel = 8;
  int _pending = 0;
  bool _closed = false;
  ServerSocket? _desktop;
  final _reads = StreamController<void>.broadcast();
  @override
  Stream<void> get reads => _reads.stream;

  static Future<LocalEditorEndpoint> bind(
    EditorGrant grant, {
    bool desktop = false,
  }) async {
    final http = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final endpoint = LocalEditorEndpoint._(http, grant);
    try {
      if (desktop) endpoint._desktop = await openDesktopSocket(endpoint, grant);
      http.listen(
        endpoint._handle,
        onError: (Object _) => unawaited(endpoint.close()),
      );
      return endpoint;
    } catch (_) {
      await endpoint.close();
      rethrow;
    }
  }

  Future<void> _handle(HttpRequest request) async {
    final response = request.response;
    Future<void> reject(int code) async {
      response.statusCode = code;
      response.persistentConnection = false;
      await response.close();
    }

    _pending++;
    try {
      response.headers.set('Cache-Control', 'no-store');
      final headers = request.headers;
      if (headers.value('host') != url.authority ||
          (headers.value('origin') != null &&
              headers.value('origin') != url.origin)) {
        return await reject(403);
      }
      if (request.uri.path != url.path || request.uri.hasQuery) {
        return await reject(404);
      }
      if (!_grant.active || headers.value('authorization') != 'Bearer $token') {
        return await reject(401);
      }
      if (_desktop != null &&
          headers.value('x-mbsketch-client') != '${_grant.client.name}-stdio') {
        return await reject(403);
      }
      if (_window.elapsed >= const Duration(seconds: 1)) {
        _window.reset();
        _requests = 0;
      }
      if (_pending > maxParallel || ++_requests > requestsPerSecond) {
        return await reject(429);
      }
      if (request.method != 'POST') {
        response.headers.set('allow', 'POST');
        return await reject(405);
      }
      if (request.contentLength > maxBody) return await reject(413);
      final bytes = <int>[];
      await for (final chunk in request.timeout(const Duration(seconds: 5))) {
        if (chunk.length + bytes.length > maxBody) return await reject(413);
        bytes.addAll(chunk);
      }
      final body = jsonDecode(utf8.decode(bytes));
      if (body is! Map<String, dynamic>) return await reject(400);
      if (!_grant.active) return await reject(401);
      if (_initializing) return await reject(409);
      if (body['method'] == 'initialize') {
        if (headers.value('mcp-session-id') != null) return await reject(400);
        return await _initialize(request, body);
      }
      final transport = _transport;
      if (transport == null ||
          headers.value('mcp-session-id') != transport.sessionId) {
        return await reject(404);
      }
      await transport.handleRequest(request, body);
    } catch (_) {
      // Do not echo malformed payloads, authentication data or internal errors.
      try {
        await reject(400);
      } catch (_) {
        /* Peer has already disconnected. */
      }
    } finally {
      _pending--;
    }
  }

  // A Codex restart opens a new MCP session even while the editor stays
  // open. Replace the previous transport only after a successful handshake.
  Future<void> _initialize(
    HttpRequest request,
    Map<String, dynamic> body,
  ) async {
    _initializing = true;
    final desktop =
        request.headers.value('x-mbsketch-client') ==
        '${_grant.client.name}-stdio';
    final next = createContextServer(
      _grant,
      onRead: () {
        if (desktop && !_closed && _grant.active) _reads.add(null);
      },
    );
    final transport = StreamableHTTPServerTransport(
      options: StreamableHTTPServerTransportOptions(
        enableJsonResponse: true,
        sessionIdGenerator: newGrantSecret,
        allowedHosts: {url.authority},
        allowedOrigins: {url.origin},
      ),
    );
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

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    _grant.revoke();
    await _desktop?.close();
    await _reads.close();
    await _http.close(force: true);
    await _server?.close();
  }
}
