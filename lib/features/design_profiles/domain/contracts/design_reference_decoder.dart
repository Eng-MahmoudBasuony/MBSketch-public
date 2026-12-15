import 'dart:typed_data';

import '../design_profile.dart';

abstract interface class DesignReferenceDecoder {
  Future<DesignReference> import(String name, Uint8List bytes);
}
