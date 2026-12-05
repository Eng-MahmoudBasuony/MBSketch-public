import 'dart:typed_data';

/// A selected source; reading it does not require a widget or platform plugin.
class SyncInputFile {
  const SyncInputFile({
    required this.name,
    required this.length,
    required this.read,
  });
  final String name;
  final Future<int> Function() length;
  final Future<Uint8List> Function() read;
}

abstract interface class SyncInputSelection {
  Future<SyncInputFile?> selectScript();
  Future<List<SyncInputFile>> selectAudio();
}
