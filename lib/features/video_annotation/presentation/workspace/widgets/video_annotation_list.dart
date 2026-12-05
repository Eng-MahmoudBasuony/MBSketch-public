import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../domain/video_annotation_document.dart';
import '../../../../design_system/presentation/typography/app_text.dart';

class VideoAnnotationList extends StatelessWidget {
  const VideoAnnotationList({
    super.key,
    required this.document,
    required this.selected,
    required this.onSelect,
    required this.onInspect,
    required this.onGeometry,
    required this.onDelete,
  });
  final VideoAnnotationDocument document;
  final String? selected;
  final ValueChanged<String> onSelect;
  final ValueChanged<VideoAnnotation> onInspect, onGeometry, onDelete;
  @override
  Widget build(BuildContext context) => ListView.builder(
    itemCount: document.annotations.length,
    itemBuilder: (context, index) {
      final annotation = document.annotations[index];
      return ListTile(
        key: ValueKey(annotation.id),
        selected: selected == annotation.id,
        title: AppText(
          annotation.graphic.name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: PopupMenuButton<_AnnotationAction>(
          tooltip: context.l10n.annotationProperties,
          enabled: !annotation.graphic.locked,
          onSelected: (action) {
            switch (action) {
              case _AnnotationAction.timing:
                onInspect(annotation);
              case _AnnotationAction.geometry:
                onGeometry(annotation);
              case _AnnotationAction.delete:
                onDelete(annotation);
            }
          },
          itemBuilder: (context) => [
            PopupMenuItem(
              value: _AnnotationAction.timing,
              child: AppText(context.l10n.annotationTiming),
            ),
            PopupMenuItem(
              value: _AnnotationAction.geometry,
              child: AppText(context.l10n.annotationPositionSize),
            ),
            PopupMenuItem(
              value: _AnnotationAction.delete,
              child: AppText(context.l10n.deleteAnnotation),
            ),
          ],
        ),
        onTap: () {
          onSelect(annotation.id);
          onInspect(annotation);
        },
      );
    },
  );
}

enum _AnnotationAction { timing, geometry, delete }
