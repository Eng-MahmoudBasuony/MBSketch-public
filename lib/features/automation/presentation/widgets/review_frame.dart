import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../design_system/presentation/images/app_image.dart';
import '../../../design_system/presentation/typography/app_text.dart';

class ReviewFrame extends StatelessWidget {
  const ReviewFrame({
    super.key,
    required this.png,
    required this.label,
    this.seconds,
  });
  final Uint8List png;
  final String label;
  final String? seconds;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(4),
    child: Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: AppImage.memory(png),
        ),
        const SizedBox(height: 6),
        AppText(
          seconds == null ? label : '$label  $seconds',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
      ],
    ),
  );
}
