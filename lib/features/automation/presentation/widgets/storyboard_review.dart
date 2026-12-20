import 'package:flutter/material.dart';

import '../../../../l10n/app_strings.dart';
import '../../domain/preview_frame.dart';
import 'review_frame.dart';

class StoryboardReview extends StatelessWidget {
  const StoryboardReview({super.key, required this.scenes});
  final List<PreviewFrame> scenes;
  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final (i, frame) in scenes.indexed)
        SizedBox(
          width: 290,
          child: ReviewFrame(
            png: frame.png,
            label: '${context.l10n.scene} ${i + 1}',
          ),
        ),
    ],
  );
}
