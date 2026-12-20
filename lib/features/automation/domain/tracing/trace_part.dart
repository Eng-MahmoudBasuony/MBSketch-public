import 'dart:typed_data';
import 'dart:ui';

typedef TracePart = ({String name, List<String> paths});
typedef SeparateObjects = Future<List<TracePart>> Function(
  Uint8List png,
  Size size,
  int limit,
  bool Function() current,
);
