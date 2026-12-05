import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../domain/video_annotation_document.dart';
import '../../../../design_system/presentation/typography/app_text.dart';

/// Existing targets keep their document identity; choosing one only opens a
/// temporary review. Analysis and document history belong to the review owner.
class VideoTrackingTargetMenu extends StatelessWidget {
  const VideoTrackingTargetMenu({
    super.key,
    required this.document,
    required this.enabled,
    required this.onReview,
  });

  final VideoAnnotationDocument document;
  final bool enabled;
  final ValueChanged<String> onReview;

  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
    tooltip: context.l10n.reviewSavedTracking,
    enabled: enabled && document.targets.isNotEmpty,
    icon: const Icon(Icons.manage_search),
    onSelected: onReview,
    itemBuilder: (context) => [
      for (var index = 0; index < document.targets.length; index++)
        PopupMenuItem(
          value: document.targets[index].id,
          child: AppText('${context.l10n.trackingTarget} ${index + 1}'),
        ),
    ],
  );
}
