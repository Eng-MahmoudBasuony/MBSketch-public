import 'dart:typed_data';

/// A chooser result exposes lazy reads without leaking a platform file type.
class DirectorMediaSelection {
  const DirectorMediaSelection({
    required this.name,
    required this.length,
    required this.readBytes,
  });
  final String name;
  final Future<int> Function() length;
  final Future<Uint8List> Function() readBytes;
}

typedef SelectDirectorMedia = Future<DirectorMediaSelection?> Function();
