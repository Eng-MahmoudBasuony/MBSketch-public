/// Extract only a typed signal from transport errors. Never retain credentials,
/// prompts, raw server diagnostics, or an arbitrary error message in app state.
bool isCodexAuthRejection(Object? error) {
  if (error is Map) {
    if (error['code'] == 'invalid_api_key' || error['code'] == 'unauthorized') {
      return true;
    }
    return isCodexAuthRejection(error['message']) ||
        isCodexAuthRejection(error['error']);
  }
  return error is String &&
      error.length <= 8192 &&
      (error.contains('invalid_api_key') || error.contains('401 Unauthorized'));
}

/// Some CLI versions report native image-tool authentication failures only on
/// stderr. Require the image failure marker and a thread ID to avoid attributing
/// unrelated account/tool failures to the active image request.
String? imageAuthFailureThread(String diagnostic) {
  if (diagnostic.length > 8192 ||
      !diagnostic.contains('image generation failed:') ||
      !isCodexAuthRejection(diagnostic)) {
    return null;
  }
  return RegExp(r'thread\.id="?([a-zA-Z0-9-]+)(?:"|[ ,}])')
      .firstMatch(diagnostic)
      ?.group(1);
}
