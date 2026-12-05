import 'dart:convert';

import '../../domain/sync_input_selection.dart';

class ReadSyncScript {
  const ReadSyncScript();
  static const maxBytes = 64000;

  Future<String?> call(SyncInputFile file, {bool Function()? isCurrent}) async {
    final length = await file.length();
    if (isCurrent != null && !isCurrent()) return null;
    if (length > maxBytes) {
      throw const FormatException('Script is too large.');
    }
    final bytes = await file.read();
    if (isCurrent != null && !isCurrent()) return null;
    if (bytes.length > maxBytes) {
      throw const FormatException('Script is too large.');
    }
    return utf8.decode(bytes);
  }
}
