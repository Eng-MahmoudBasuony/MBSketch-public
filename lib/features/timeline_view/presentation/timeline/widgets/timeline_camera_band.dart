import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/document/domain/project.dart';
import '../../../../../l10n/app_strings.dart';
import '../../../../focus/domain/focus_effect.dart';

import 'timeline_band.dart';

class TimelineCameraBand extends StatelessWidget {
  const TimelineCameraBand({
    super.key,
    required this.scene,
    required this.camera,
    required this.contentStart,
    required this.visualWidth,
    required this.selected,
    required this.onTap,
    required this.onMenu,
  });

  final Scene scene;
  final CameraMove camera;
  final double contentStart;
  final double visualWidth;
  final bool selected;
  final VoidCallback onTap;
  final ValueChanged<Offset>? onMenu;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final effect = FocusEffect.of(camera);
    var title =
        '${camera.start.toStringAsFixed(2)}–${camera.end.toStringAsFixed(2)} ${context.l10n.secondsUnit}';
    if (effect != null) {
      final targets = scene.graphics.where(
        (g) => effect.targetIds.contains(g.id),
      );
      title =
          '${(camera.enabled ? context.l10n.focus : context.l10n.focusDisabled)}: ${targets.isEmpty ? context.l10n.missingFocusTargets : targets.map((g) => g.name).join(' · ')}';
    }
    final interval =
        '\u2066${(contentStart + camera.start).toStringAsFixed(2)}–${(contentStart + (effect?.end ?? camera.end)).toStringAsFixed(2)}\u2069 ${context.l10n.secondsUnit}';
    final details = effect == null
        ? '$title · $interval'
        : '$title · $interval\n${context.l10n.focusTransitionS}: ${effect.transition.toStringAsFixed(2)} · ${context.l10n.focusHoldS}: ${effect.hold.toStringAsFixed(2)}${effect.returnToStart ? ' · ${context.l10n.returnTransitionS}: ${effect.returnTransition.toStringAsFixed(2)}' : ''}';
    return GestureDetector(
      onSecondaryTapDown: onMenu == null
          ? null
          : (d) => onMenu!(d.globalPosition),
      onLongPressStart: onMenu == null
          ? null
          : (d) => onMenu!(d.globalPosition),
      child: Tooltip(
        message: details,
        child: visualWidth < 28
            ? Semantics(
                label: details,
                button: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onTap,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      width: math.max(1, visualWidth),
                      decoration: BoxDecoration(
                        color: selected
                            ? colors.primaryContainer
                            : colors.tertiaryContainer,
                        border: Border.all(
                          color: selected ? colors.primary : colors.tertiary,
                        ),
                      ),
                    ),
                  ),
                ),
              )
            : Stack(
                children: [
                  Positioned.fill(
                    child: TimelineBand(
                      title,
                      camera.enabled
                          ? Icons.videocam_outlined
                          : Icons.videocam_off_outlined,
                      onTap,
                      color: colors.tertiaryContainer,
                      isSelected: selected,
                    ),
                  ),
                  if (effect != null && effect.end > effect.start)
                    Positioned(
                      left: 3,
                      right: 3,
                      bottom: 2,
                      height: 3,
                      child: IgnorePointer(
                        child: Row(
                          children: [
                            Expanded(
                              flex: math.max(
                                1,
                                (effect.transition * 1000).round(),
                              ),
                              child: ColoredBox(color: colors.tertiary),
                            ),
                            Expanded(
                              flex: math.max(1, (effect.hold * 1000).round()),
                              child: ColoredBox(
                                color: colors.tertiary.withValues(alpha: .35),
                              ),
                            ),
                            if (effect.returnToStart)
                              Expanded(
                                flex: math.max(
                                  1,
                                  (effect.returnTransition * 1000).round(),
                                ),
                                child: ColoredBox(color: colors.tertiary),
                              ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}
