import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/typography/app_text.dart';

/// Presentation coordinates already projected by the editor's canvas transform.
@immutable
class DrawingOrderBadge {
  const DrawingOrderBadge({
    required this.graphicId,
    required this.name,
    required this.order,
    required this.anchor,
    this.chosen = false,
  });

  final String graphicId, name;
  final int order;
  final Offset anchor;
  final bool chosen;
}

/// Editor-only annotations: never capture input or participate in rendering.
class DrawingOrderOverlay extends StatelessWidget {
  const DrawingOrderOverlay({super.key, required this.badges});

  final List<DrawingOrderBadge> badges;
  static const _badgePadding = EdgeInsets.symmetric(horizontal: 8, vertical: 4);

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return IgnorePointer(
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          for (final badge in badges)
            Positioned.fill(
              key: ValueKey('drawing-order-badge-${badge.graphicId}'),
              child: CustomSingleChildLayout(
                delegate: _BadgePlacement(badge.anchor),
                child: Semantics(
                  label: context.l10n.drawingOrderDescription(
                    badge.order,
                    badge.name,
                  ),
                  child: ExcludeSemantics(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: badge.chosen
                            ? colors.primary
                            : colors.surfaceContainerHighest,
                        border: Border.all(color: colors.outline),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Padding(
                        padding: _badgePadding,
                        child: AppText(
                          badge.order.toString(),
                          style: Theme.of(context).textTheme.labelLarge
                              ?.copyWith(
                                color: badge.chosen
                                    ? colors.onPrimary
                                    : colors.onSurface,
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
    );
  }
}

/// The actual localized/scaled badge size determines its edge correction.
class _BadgePlacement extends SingleChildLayoutDelegate {
  const _BadgePlacement(this.anchor);

  final Offset anchor;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints.loosen();

  @override
  Offset getPositionForChild(Size size, Size childSize) => Offset(
    anchor.dx.clamp(0.0, math.max(0.0, size.width - childSize.width)),
    anchor.dy.clamp(0.0, math.max(0.0, size.height - childSize.height)),
  );

  @override
  bool shouldRelayout(_BadgePlacement oldDelegate) =>
      anchor != oldDelegate.anchor;
}
