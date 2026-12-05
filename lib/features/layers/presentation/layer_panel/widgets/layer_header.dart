import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/document/domain/project.dart';
import '../../../../../core/rendering/artwork.dart';
import '../../../../../core/rendering/board_background_painter.dart';
import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/buttons/app_icon_button.dart';
import '../../../../design_system/presentation/feedback/app_progress_indicator.dart';
import '../../../../design_system/presentation/typography/app_text.dart';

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
    final largeTargets = _largeLayerTargets(context);
    if (compact) {
      Widget row({bool showThumbnail = true}) => Row(
        textDirection: TextDirection.ltr,
        children: [
          if (showThumbnail)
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
          if (showThumbnail) const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Tooltip(
                  message: graphic.name,
                  child: AppText(
                    graphic.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
                AppText(
                  context.l10n.drawSWaitS(
                    graphic.duration.toStringAsFixed(1),
                    graphic.delay.toStringAsFixed(1),
                  ),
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
            label: (graphic.visible
                ? context.l10n.hideLayer
                : context.l10n.showLayer),
            active: !graphic.visible,
            onPressed: onVisibility,
            size: 28,
          ),
          LayerAction(
            icon: graphic.locked
                ? Icons.lock_outline
                : Icons.lock_open_outlined,
            label: (graphic.locked
                ? context.l10n.unlockLayer
                : context.l10n.lockLayer),
            active: graphic.locked,
            onPressed: onLock,
            size: 28,
          ),
          IgnorePointer(
            ignoring: !canReorder,
            child: ReorderableDragStartListener(
              index: index,
              child: Tooltip(
                message: context.l10n.dragReorderLayers,
                child: MouseRegion(
                  cursor: SystemMouseCursors.grab,
                  child: SizedBox(
                    width: largeTargets ? _minimumLayerTouchTarget : 24,
                    height: largeTargets ? _minimumLayerTouchTarget : 36,
                    child: const Icon(Icons.drag_indicator, size: 18),
                  ),
                ),
              ),
            ),
          ),
        ],
      );
      if (!largeTargets) return row();
      return LayoutBuilder(
        builder: (context, constraints) {
          const actionsWidth = _minimumLayerTouchTarget * 3;
          const minimumLabelWidth = 48.0;
          const thumbnailWidth = 36.0 + 8;
          final minimumRowWidth = actionsWidth + minimumLabelWidth;
          final showThumbnail =
              constraints.maxWidth >= minimumRowWidth + thumbnailWidth;
          // A narrow row scrolls instead of shrinking buttons or hiding the
          // layer name. The surrounding layer row remains 48dp high.
          final content = constraints.maxWidth < minimumRowWidth
              ? SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  reverse: Directionality.of(context) == TextDirection.rtl,
                  child: SizedBox(
                    width: minimumRowWidth,
                    child: row(showThumbnail: false),
                  ),
                )
              : row(showThumbnail: showThumbnail);
          return Semantics(
            container: true,
            label: graphic.name,
            child: content,
          );
        },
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
                          child: AppProgressIndicator(strokeWidth: 2),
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
                child: AppText(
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
                    label: (graphic.locked
                        ? context.l10n.unlockLayer
                        : context.l10n.lockLayer),
                    active: graphic.locked,
                    onPressed: onLock,
                  ),
                  LayerAction(
                    icon: graphic.visible
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    label: (graphic.visible
                        ? context.l10n.hideLayer
                        : context.l10n.showLayer),
                    active: !graphic.visible,
                    onPressed: onVisibility,
                  ),
                  ReorderableDragStartListener(
                    index: index,
                    child: Tooltip(
                      message: context.l10n.dragReorderLayers,
                      child: Semantics(
                        label: context.l10n.dragReorderLayers,
                        child: MouseRegion(
                          cursor: SystemMouseCursors.grab,
                          child: SizedBox(
                            width: largeTargets ? _minimumLayerTouchTarget : 36,
                            height: largeTargets
                                ? _minimumLayerTouchTarget
                                : 36,
                            child: Center(
                              child: Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  border: Border.all(
                                    color: colors.outlineVariant,
                                  ),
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
    final hitSize = _largeLayerTargets(context)
        ? math.max(size, _minimumLayerTouchTarget)
        : size;
    final decoration = BoxDecoration(
      color: active ? colors.primaryContainer : colors.surface,
      border: Border.all(
        color: active ? colors.primary : colors.outlineVariant,
      ),
      borderRadius: BorderRadius.circular(8),
    );
    final button = AppIconButton(
      tooltip: label,
      onPressed: onPressed,
      padding: EdgeInsets.zero,
      color: active ? colors.onPrimaryContainer : colors.onSurfaceVariant,
      icon: Icon(icon, size: 19),
    );
    return Semantics(
      label: label,
      button: true,
      enabled: true,
      toggled: active,
      onTap: onPressed,
      excludeSemantics: true,
      child: SizedBox(
        width: hitSize,
        height: hitSize,
        child: hitSize == size
            ? DecoratedBox(decoration: decoration, child: button)
            : Stack(
                alignment: Alignment.center,
                children: [
                  IgnorePointer(
                    child: SizedBox.square(
                      dimension: size,
                      child: DecoratedBox(decoration: decoration),
                    ),
                  ),
                  Positioned.fill(child: button),
                ],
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

/// Scope the interaction platform of embedded layer controls without changing
/// Flutter chrome, document rendering or native integration in their host.
/// Accessibility navigation still requires large targets in every scope.
class LayerInteractionTheme extends InheritedWidget {
  const LayerInteractionTheme({
    super.key,
    required this.platform,
    required super.child,
  });
  final TargetPlatform platform;

  static TargetPlatform platformOf(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<LayerInteractionTheme>()
          ?.platform ??
      Theme.of(context).platform;

  @override
  bool updateShouldNotify(LayerInteractionTheme oldWidget) =>
      platform != oldWidget.platform;
}

const _minimumLayerTouchTarget = 48.0;

bool _largeLayerTargets(BuildContext context) =>
    MediaQuery.maybeOf(context)?.accessibleNavigation == true ||
    switch (LayerInteractionTheme.platformOf(context)) {
      TargetPlatform.android ||
      TargetPlatform.iOS ||
      TargetPlatform.fuchsia => true,
      TargetPlatform.linux ||
      TargetPlatform.macOS ||
      TargetPlatform.windows => false,
    };
