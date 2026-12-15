import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/document/domain/project.dart';
import '../../../../../core/rendering/renderer.dart';
import '../../../../../core/rendering/timeline.dart';
import '../../../../../core/rendering/timeline_layout.dart';
import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/buttons/app_icon_button.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import 'scene_filmstrip.dart';

class TimelineSceneDrag {
  const TimelineSceneDrag(this.owner, this.id);
  final Object owner;
  final String id;
}

/// Shares drag identity across the handle and long-press surface. The strip
/// retains the reorder session, viewport and shared filmstrip cache.
class TimelineSceneCard extends StatelessWidget {
  const TimelineSceneCard({
    super.key,
    required this.item,
    required this.project,
    required this.plan,
    required this.renderer,
    required this.filmstripCache,
    required this.selected,
    required this.fitted,
    required this.visualWidth,
    required this.drag,
    required this.dragging,
    required this.onStart,
    required this.onFinish,
    required this.onSelect,
    required this.onMenu,
    required this.onPreview,
  });
  final TimelineCard item;
  final DoodleProject project;
  final ProjectPlan? plan;
  final DoodleRenderer renderer;
  final FilmstripCache filmstripCache;
  final bool selected, fitted, dragging;
  final double visualWidth;
  final TimelineSceneDrag drag;
  final VoidCallback onStart, onFinish;
  final ValueChanged<int> onSelect;
  final void Function(int, Offset) onMenu;
  final ValueChanged<int>? onPreview;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final scene = project.scenes[item.index];
    final plan = this.plan;
    final thin = fitted && visualWidth < 28;
    Offset? doubleTapPoint;
    Widget feedback() => Material(
      elevation: 8,
      borderRadius: BorderRadius.circular(8),
      color: colors.primaryContainer,
      child: SizedBox(
        width: 180,
        height: 48,
        child: Center(
          child: AppText(
            scene.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
    );
    final grip = Draggable<TimelineSceneDrag>(
      data: drag,
      maxSimultaneousDrags: project.scenes.length > 1 ? 1 : 0,
      dragAnchorStrategy: pointerDragAnchorStrategy,
      feedback: feedback(),
      onDragStarted: onStart,
      onDragEnd: (_) => onFinish(),
      child: MouseRegion(
        cursor: SystemMouseCursors.grab,
        child: Tooltip(
          message: context.l10n.dragReorderScenes,
          child: Padding(
            key: ValueKey('scene-drag-${scene.id}'),
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: const Icon(Icons.drag_indicator, size: 14),
          ),
        ),
      ),
    );
    final child = Container(
      key: ValueKey('timeline-scene-${scene.id}'),
      width: item.width,
      height: 70,
      decoration: BoxDecoration(
        color: selected
            ? colors.primaryContainer.withValues(alpha: .35)
            : colors.surfaceContainerHigh,
        border: Border.all(
          color: selected ? colors.primary : colors.outlineVariant,
          width: selected ? 2 : 1,
        ),
        borderRadius: BorderRadius.circular(4),
      ),
      child: fitted
          ? Row(
              children: [
                grip,
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Row(
                          children: [
                            Expanded(
                              child: AppText(
                                scene.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.labelSmall,
                              ),
                            ),
                            if (item.width >= 280)
                              AppText(
                                '${item.duration.toStringAsFixed(1)} ${context.l10n.secondsUnit}',
                                style: Theme.of(context).textTheme.labelSmall,
                              ),
                          ],
                        ),
                      ),
                      if (plan != null)
                        Expanded(
                          child: SceneFilmstrip(
                            plan: plan.segments[item.index].plan,
                            settings: plan.project.settings,
                            renderer: renderer,
                            cache: filmstripCache,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            )
          : Column(
              children: [
                SizedBox(
                  height: 19,
                  child: Row(
                    children: [
                      grip,
                      if (item.width >= 48)
                        Expanded(
                          child: AppText(
                            ' ${scene.name}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11),
                          ),
                        ),
                      if (item.width >= 64)
                        AppText(
                          '${item.duration.toStringAsFixed(1)}${context.l10n.secondsUnit} ',
                          style: const TextStyle(fontSize: 10),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: plan == null
                      ? const SizedBox()
                      : Align(
                          alignment: Alignment.centerLeft,
                          child: AspectRatio(
                            aspectRatio: project.settings.size.aspectRatio,
                            child: CustomPaint(
                              painter: ScenePainter(
                                renderer: renderer,
                                plan: plan,
                                time: 0,
                                editorScene: item.index,
                                editorSceneId: scene.id,
                              ),
                            ),
                          ),
                        ),
                ),
              ],
            ),
    );
    return LongPressDraggable<TimelineSceneDrag>(
      data: drag,
      maxSimultaneousDrags: project.scenes.length > 1 ? 1 : 0,
      dragAnchorStrategy: pointerDragAnchorStrategy,
      feedback: feedback(),
      onDragStarted: onStart,
      onDragEnd: (_) => onFinish(),
      child: Tooltip(
        triggerMode: TooltipTriggerMode.manual,
        message:
            '${scene.name} · ${item.duration.toStringAsFixed(1)}${context.l10n.secondsUnit}',
        child: Opacity(
          opacity: dragging ? .35 : 1,
          child: Stack(
            children: [
              GestureDetector(
                onTap: () => onSelect(item.index),
                onSecondaryTapUp: (d) => onMenu(item.index, d.globalPosition),
                onDoubleTapDown: (d) => doubleTapPoint = d.globalPosition,
                onDoubleTap: () {
                  if (doubleTapPoint != null) {
                    onMenu(item.index, doubleTapPoint!);
                  }
                },
                child: thin
                    ? Align(
                        alignment: Alignment.centerLeft,
                        child: Container(
                          width: math.max(1, visualWidth),
                          decoration: BoxDecoration(
                            color: selected
                                ? colors.primaryContainer
                                : colors.surfaceContainerHigh,
                            border: Border.all(
                              color: selected
                                  ? colors.primary
                                  : colors.outlineVariant,
                            ),
                          ),
                        ),
                      )
                    : child,
              ),
              if (!thin)
                Positioned(
                  bottom: 2,
                  left: 2,
                  child: Material(
                    color: colors.surface.withValues(alpha: .92),
                    shape: const CircleBorder(),
                    child: AppIconButton(
                      key: ValueKey('scene-preview-${scene.id}'),
                      tooltip: context.l10n.previewScene,
                      style: IconButton.styleFrom(
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: onPreview == null
                          ? null
                          : () => onPreview!(item.index),
                      icon: const Icon(Icons.play_circle_outline, size: 18),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints.tightFor(
                        width: 28,
                        height: 28,
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
