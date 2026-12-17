import 'dart:convert';
import 'dart:io';

import '../../../domain/editor_grant.dart';

Future<void> rejectRequest(HttpRequest request, int code) async {
  request.response
    ..statusCode = code
    ..persistentConnection = false;
  await request.response.close();
}

/// Enforce authorization and resource limits before dispatching JSON-RPC.
final class McpHttpRequests {
  McpHttpRequests(this._grant, this.url, this.token);
  final EditorGrant _grant;
  final Uri url;
  final String token;
  final _window = Stopwatch()..start();
  int _requests = 0;
  static const requestsPerSecond = 30;
  static const maxBody = 64 * 1024;
  static const maxParallel = 8;
  int _pending = 0;

  Future<void> handle(
    HttpRequest request, {
    required bool desktop,
    required Future<void> Function(HttpRequest, Map<String, dynamic>) dispatch,
  }) async {
    final response = request.response;
    _pending++;
    try {
      response.headers.set('Cache-Control', 'no-store');
      final headers = request.headers;
      if (headers.value('host') != url.authority ||
          (headers.value('origin') != null &&
              headers.value('origin') != url.origin)) {
        return await rejectRequest(request, 403);
      }
      if (request.uri.path != url.path || request.uri.hasQuery) {
        return await rejectRequest(request, 404);
      }
      if (!_grant.active || headers.value('authorization') != 'Bearer $token') {
        return await rejectRequest(request, 401);
      }
      if (desktop &&
          headers.value('x-mbsketch-client') != '${_grant.client.name}-stdio') {
        return await rejectRequest(request, 403);
      }
      if (_window.elapsed >= const Duration(seconds: 1)) {
        _window.reset();
        _requests = 0;
      }
      if (_pending > maxParallel || ++_requests > requestsPerSecond) {
        return await rejectRequest(request, 429);
      }
      if (request.method != 'POST') {
        response.headers.set('allow', 'POST');
        return await rejectRequest(request, 405);
      }
      if (request.contentLength > maxBody) {
        return await rejectRequest(request, 413);
      }
      final bytes = <int>[];
      await for (final chunk in request.timeout(const Duration(seconds: 5))) {
        if (chunk.length + bytes.length > maxBody) {
          return await rejectRequest(request, 413);
        }
        bytes.addAll(chunk);
      }
      final body = jsonDecode(utf8.decode(bytes));
      if (body is! Map<String, dynamic>) {
        return await rejectRequest(request, 400);
      }
      if (!_grant.active) return await rejectRequest(request, 401);
      await dispatch(request, body);
    } catch (_) {
      // Do not echo malformed payloads, authentication data or internal errors.
      try {
        await rejectRequest(request, 400);
      } catch (_) {
        /* Peer has already disconnected. */
      }
    } finally {
      _pending--;
    }
  }
}
