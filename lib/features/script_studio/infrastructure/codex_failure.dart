import 'codex_auth_failure.dart';

final class CodexFailure implements Exception {
  const CodexFailure(this.code);
  final String code;
  @override
  String toString() => code;
}

/// Whitelisted protocol categories only; raw error text never enters UI/state.
String codexFailureCode(Object? error) => _classify(error, 0);

String _classify(Object? error, int depth) {
  if (depth > 8) return 'requestFailed';
  if (error is String && isCodexAuthRejection(error)) {
    return 'authenticationRejected';
  }
  if (error is! Map) return 'requestFailed';
  if ({'invalid_api_key', 'unauthorized'}.contains(error['code']) ||
      (error['message'] is String && isCodexAuthRejection(error['message']))) {
    return 'authenticationRejected';
  }
  final code = error['code'] ?? error['type'];
  final status = error['httpStatusCode'] ?? error['statusCode'];
  if (status == 401 || status == 403) return 'authenticationRejected';
  if ({
    'connectionLost',
    'connection_error',
    'streamDisconnected',
    'responseStreamConnectionFailed',
    'httpConnectionFailed',
  }.contains(code)) {
    return 'connectionLost';
  }
  if (status == 429 ||
      {
        'rate_limit_exceeded',
        'usage_limit_reached',
        'usageLimitExceeded',
      }.contains(code)) {
    return 'limitReached';
  }
  if (status == 408 ||
      status == 504 ||
      {'request_timeout', 'timeout'}.contains(code)) {
    return 'timeout';
  }
  if (status == 502 ||
      status == 503 ||
      {'server_error', 'overloaded', 'internalServerError'}.contains(code)) {
    return 'serverUnavailable';
  }
  if (code == -32601 || code == 'model_not_found') return 'unavailable';
  if (code == -32602 ||
      {
        'invalid_request_error',
        'context_length_exceeded',
        'badRequest',
        'contextWindowExceeded',
      }.contains(code)) {
    return 'invalidRequest';
  }
  final info = error['codexErrorInfo'];
  if (info is String && info != code) {
    final classified = _classify({'type': info}, depth + 1);
    if (classified != 'requestFailed') return classified;
  }
  if (info is Map) {
    for (final key in info.keys) {
      final classified = _classify({
        'type': key,
        ...(info[key] is Map
            ? Map<String, dynamic>.from(info[key])
            : <String, dynamic>{}),
      }, depth + 1);
      if (classified != 'requestFailed') return classified;
    }
  }
  for (final key in ['data', 'error']) {
    final nested = error[key];
    if (nested is Map) {
      final result = _classify(nested, depth + 1);
      if (result != 'requestFailed') return result;
    }
  }
  return 'requestFailed';
}
