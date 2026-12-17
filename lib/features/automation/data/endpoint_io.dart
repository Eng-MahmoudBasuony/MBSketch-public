import 'dart:async';
import 'dart:io';

import '../domain/editor_grant.dart';
import 'desktop_socket.dart';
import 'mcp/transport/http_requests.dart';
import 'mcp/transport/http_session.dart';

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
  late final _session = McpHttpSession(_grant, url, () {
    if (!_closed && _grant.active) _reads.add(null);
  });
  late final _requests = McpHttpRequests(_grant, url, token);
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

  Future<void> _handle(HttpRequest request) => _requests.handle(
    request,
    desktop: _desktop != null,
    dispatch: _session.handle,
  );

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    _grant.revoke();
    await _desktop?.close();
    await _reads.close();
    await _http.close(force: true);
    await _session.close();
  }
}
