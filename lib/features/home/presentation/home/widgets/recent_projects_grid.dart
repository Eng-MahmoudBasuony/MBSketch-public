import 'package:flutter/material.dart';

import '../../../../../core/document/domain/project.dart';

/// Indices refer to the unfiltered list so menu actions retain their targets.
class RecentProjectsGrid extends StatelessWidget {
  const RecentProjectsGrid({
    super.key,
    required this.projects,
    required this.indices,
    required this.enabled,
    required this.itemBuilder,
    required this.onDrop,
  });
  final List<DoodleProject> projects;
  final List<int> indices;
  final bool enabled;
  final IndexedWidgetBuilder itemBuilder;
  final void Function(String fromId, String toId) onDrop;
  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final columns = box.maxWidth >= 1060
            ? 3
            : box.maxWidth >= 650
            ? 2
            : 1;
        final width = (box.maxWidth - (columns - 1) * 16) / columns;
        return Wrap(
          spacing: 16,
          runSpacing: 12,
          children: [
            for (final index in indices)
              SizedBox(
                width: width,
                child: DragTarget<String>(
                  onWillAcceptWithDetails: (details) =>
                      enabled && details.data != projects[index].id,
                  onAcceptWithDetails: (details) {
                    onDrop(details.data, projects[index].id);
                  },
                  builder: (context, candidates, rejected) =>
                      LongPressDraggable<String>(
                        data: projects[index].id,
                        maxSimultaneousDrags: !enabled ? 0 : 1,
                        onDragStarted: Tooltip.dismissAllToolTips,
                        feedback: Material(
                          color: Colors.transparent,
                          child: SizedBox(
                            width: width,
                            child: itemBuilder(context, index),
                          ),
                        ),
                        childWhenDragging: Opacity(
                          opacity: .4,
                          child: itemBuilder(context, index),
                        ),
                        child: itemBuilder(context, index),
                      ),
                ),
              ),
          ],
        );
      },
    );
  }
}
