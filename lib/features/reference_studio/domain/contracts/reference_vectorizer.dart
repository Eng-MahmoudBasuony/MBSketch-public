import 'dart:typed_data';

abstract interface class ReferenceVectorizer {
  Future<String> trace(Uint8List png);
}

/// Native conversion owns subprocesses; cancellation is a separate capability.
abstract interface class CancellableReferenceVectorizer
    implements ReferenceVectorizer {
  Future<void> cancel();
}
