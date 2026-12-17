import 'package:flutter/material.dart';

import '../../../../../core/document/domain/project.dart';
import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/menus/app_menu.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import '../project_preview_service.dart';
import 'project_preview.dart';

part 'recent_project_menu.dart';

class RecentProjectCard extends StatelessWidget {
  const RecentProjectCard({
    super.key,
    required this.project,
    required this.path,
    required this.index,
    required this.count,
    required this.busy,
    required this.visual,
    required this.canReveal,
    required this.previews,
    required this.onOpen,
    required this.onAction,
  });
  final DoodleProject project;
  final String? path;
  final int index, count;
  final bool busy, visual, canReveal;
  final ProjectPreviewService previews;
  final VoidCallback onOpen;
  final ValueChanged<String> onAction;

  @override
  Widget build(BuildContext context) {
    final tile = ListTile(
      contentPadding: const EdgeInsetsDirectional.fromSTEB(16, 6, 8, 6),
      leading: const Icon(Icons.description_outlined),
      title: AppText(
        project.title,
        textDirection: TextDirection.ltr,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Tooltip(
        message: path ?? context.l10n.localProjectSnapshot,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppText(
              context.l10n.sceneCount(project.scenes.length),
              maxLines: 1,
            ),
            AppText(
              path ?? context.l10n.localProjectSnapshot,
              textDirection: path == null ? null : TextDirection.ltr,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
      onTap: busy ? null : onOpen,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!visual)
            ReorderableDragStartListener(
              index: index,
              enabled: !busy,
              child: Tooltip(
                message: context.l10n.dragReorder,
                child: const Padding(
                  padding: EdgeInsets.all(10),
                  child: Icon(Icons.drag_indicator, size: 20),
                ),
              ),
            ),
          if (!busy)
            _RecentProjectMenu(
              index: index,
              count: count,
              hasPath: path != null,
              canReveal: canReveal,
              onAction: onAction,
            ),
        ],
      ),
    );
    return Card(
      elevation: 0,
      margin: const EdgeInsets.symmetric(vertical: 4),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: visual
          ? Column(
              children: [
                ProjectPreview(
                  project: project,
                  service: previews,
                  onOpen: busy ? null : onOpen,
                ),
                tile,
              ],
            )
          : tile,
    );
  }
}
