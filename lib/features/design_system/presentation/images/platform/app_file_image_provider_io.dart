import 'dart:io';

import 'package:flutter/painting.dart';

ImageProvider<Object> appFileImageProvider(String path, {double scale = 1.0}) =>
    FileImage(File(path), scale: scale);
