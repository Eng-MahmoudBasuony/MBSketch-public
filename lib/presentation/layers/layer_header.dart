import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../domain/project.dart';
import '../../engine/artwork.dart';
import '../../engine/board_background_painter.dart';
import '../../l10n/app_strings.dart';

/// The thumbnail shares cached export artwork; visibility only dims its display.
class LayerHeader extends StatelessWidget {
  const LayerHeader({
    super.key,
    required this.graphic,
    required this.artworks,
    required this.index,
    required this.onLock,
    required this.onVisibility,
    this.compact = false,
    this.canReorder = true,
  });
  final Graphic graphic;
  final ArtworkStore artworks;
  final int index;
  final VoidCallback onLock, onVisibility;
  final bool compact;
  final bool canReorder;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    if (compact) {
      return Row(
        textDirection: TextDirection.ltr,
        children: [
          SizedBox(
            width: 36,
            height: 36,
            child: RepaintBoundary(
              child: FutureBuilder<Artwork>(
                future: artworks.load(graphic),
                builder: (context, snapshot) => snapshot.hasData
                    ? CustomPaint(
                        painter: LayerThumbnailPainter(snapshot.data!),
                      )
                    : const Icon(Icons.image_outlined, size: 20),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Tooltip(
                  message: graphic.name,
                  child: Text(
                    graphic.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
                Text(
                  context
                      .tr('Draw {duration}s · wait {delay}s')
                      .replaceAll(
                        '{duration}',
                        graphic.duration.toStringAsFixed(1),
                      )
                      .replaceAll('{delay}', graphic.delay.toStringAsFixed(1)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall
                      ?.copyWith(color: colors.onSurfaceVariant),
                ),
              ],
            ),
          ),
          LayerAction(
            icon: graphic.visible
                ? Icons.visibility_outlined
                : Icons.visibility_off_outlined,
            label: context.tr(graphic.visible ? 'Hide layer' : 'Show layer'),
            active: !graphic.visible,
            onPressed: onVisibility,
            size: 28,
          ),
          LayerAction(
            icon: graphic.locked
                ? Icons.lock_outline
                : Icons.lock_open_outlined,
            label: context.tr(graphic.locked ? 'Unlock layer' : 'Lock layer'),
            active: graphic.locked,
            onPressed: onLock,
            size: 28,
          ),
          IgnorePointer(
            ignoring: !canReorder,
            child: ReorderableDragStartListener(
              index: index,
              child: Tooltip(
                message: context.tr('Drag to reorder layers'),
                child: MouseRegion(
                  cursor: SystemMouseCursors.grab,
                  child: const SizedBox(
                    width: 24,
                    height: 36,
                    child: Icon(Icons.drag_indicator, size: 18),
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          image: true,
          label: graphic.name,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              width: 72,
              height: 72,
              child: Opacity(
                opacity: graphic.visible ? 1 : .4,
                child: FutureBuilder<Artwork>(
                  future: artworks.load(graphic),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const Center(
                        child: SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      );
                    }
                    if (!snapshot.hasData) {
                      return const Center(
                        child: Icon(Icons.broken_image_outlined),
                      );
                    }
                    return CustomPaint(
                      painter: LayerThumbnailPainter(snapshot.data!),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  graphic.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: graphic.visible
                        ? colors.onSurface
                        : colors.onSurfaceVariant,
                  ),
                ),
              ),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  LayerAction(
                    icon: graphic.locked
                        ? Icons.lock_outline
                        : Icons.lock_open_outlined,
                    label: context.tr(
                      graphic.locked ? 'Unlock layer' : 'Lock layer',
                    ),
                    active: graphic.locked,
                    onPressed: onLock,
                  ),
                  LayerAction(
                    icon: graphic.visible
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    label: context.tr(
                      graphic.visible ? 'Hide layer' : 'Show layer',
                    ),
                    active: !graphic.visible,
                    onPressed: onVisibility,
                  ),
                  ReorderableDragStartListener(
                    index: index,
                    child: Tooltip(
                      message: context.tr('Drag to reorder layers'),
                      child: Semantics(
                        label: context.tr('Drag to reorder layers'),
                        child: MouseRegion(
                          cursor: SystemMouseCursors.grab,
                          child: Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              border: Border.all(color: colors.outlineVariant),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(
                              Icons.drag_indicator,
                              size: 20,
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class LayerAction extends StatelessWidget {
  const LayerAction({
    super.key,
    required this.icon,
    required this.label,
    required this.active,
    required this.onPressed,
    this.size = 36,
  });
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onPressed;
  final double size;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      toggled: active,
      child: SizedBox(
        width: size,
        height: size,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: active ? colors.primaryContainer : colors.surface,
            border: Border.all(
              color: active ? colors.primary : colors.outlineVariant,
            ),
            borderRadius: BorderRadius.circular(8),
          ),
          child: IconButton(
            tooltip: label,
            onPressed: onPressed,
            padding: EdgeInsets.zero,
            color: active ? colors.onPrimaryContainer : colors.onSurfaceVariant,
            icon: Icon(icon, size: 19),
          ),
        ),
      ),
    );
  }
}

class LayerThumbnailPainter extends CustomPainter {
  const LayerThumbnailPainter(this.artwork);
  final Artwork artwork;
  @override
  void paint(Canvas canvas, Size size) {
    BoardBackgroundPainter.checkerboard(canvas, size);
    final scale = math.min(
      (size.width - 12) / artwork.size.width,
      (size.height - 12) / artwork.size.height,
    );
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.translate(
      (size.width - artwork.size.width * scale) / 2,
      (size.height - artwork.size.height * scale) / 2,
    );
    canvas.scale(scale);
    artwork.paint(canvas);
    canvas.restore();
  }

  @override
  bool shouldRepaint(LayerThumbnailPainter oldDelegate) =>
      !identical(artwork, oldDelegate.artwork);
}
