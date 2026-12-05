import 'package:flutter/painting.dart';

ImageProvider<Object> appFileImageProvider(String path, {double scale = 1.0}) =>
    throw UnsupportedError(
      'Local file paths require a native platform; use AppImage.memory for picked web files.',
    );
