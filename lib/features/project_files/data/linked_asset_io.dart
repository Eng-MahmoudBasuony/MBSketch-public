import 'dart:io';
import 'dart:typed_data';

Future<Uint8List?> readLinkedAsset(String path, String? projectPath) async {
  final portable = path.replaceAll('\\', '/');
  final candidates = <String>{
    if (portable.startsWith('/')) portable,
    if (projectPath != null) ...[
      if (!portable.startsWith('/') &&
          !RegExp(r'^[A-Za-z]:').hasMatch(portable))
        '${File(projectPath).parent.path}/$portable',
      '${File(projectPath).parent.path}/${portable.split('/').last}',
    ],
  };
  for (final candidate in candidates) {
    try {
      final f = File(candidate);
      if (await f.exists()) return await f.readAsBytes();
    } on FileSystemException {
      /* A relocated or sandbox-inaccessible file can be relinked in settings. */
    }
  }
  return null;
}
