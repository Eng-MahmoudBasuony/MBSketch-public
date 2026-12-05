import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../../design_system/presentation/images/app_image.dart';

/// Retains one exact decoded source for this mounted reference preview.
class ReferenceEncodedImage extends StatefulWidget {
  const ReferenceEncodedImage({
    super.key,
    required this.data,
    this.fit,
    this.alignment = Alignment.center,
    this.gaplessPlayback = false,
  });
  final String data;
  final BoxFit? fit;
  final AlignmentGeometry alignment;
  final bool gaplessPlayback;
  @override
  State<ReferenceEncodedImage> createState() => _ReferenceEncodedImageState();
}

class _ReferenceEncodedImageState extends State<ReferenceEncodedImage> {
  late Uint8List bytes;
  @override
  void initState() {
    super.initState();
    bytes = base64Decode(widget.data);
  }

  @override
  void didUpdateWidget(covariant ReferenceEncodedImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.data != widget.data) bytes = base64Decode(widget.data);
  }

  @override
  Widget build(BuildContext context) => AppImage.memory(
    bytes,
    fit: widget.fit,
    alignment: widget.alignment,
    gaplessPlayback: widget.gaplessPlayback,
  );
}
