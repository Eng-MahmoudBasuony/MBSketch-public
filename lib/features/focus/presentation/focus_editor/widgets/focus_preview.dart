import 'package:flutter/material.dart';

import '../../../../../core/document/domain/project.dart';
import '../../../../../core/rendering/renderer.dart';
import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/buttons/app_icon_button.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import '../focus_draft_cubit.dart';
import 'focus_canvas.dart';

class FocusPreview extends StatelessWidget {
  const FocusPreview({
    super.key,
    required this.state,
    required this.settings,
    required this.renderer,
    required this.clock,
    required this.moving,
    required this.onPlay,
    required this.onShowFrame,
  });
  final FocusDraftState state;
  final ProjectSettings settings;
  final DoodleRenderer? renderer;
  final ValueNotifier<double> clock;
  final bool moving;
  final VoidCallback? onPlay;
  final VoidCallback onShowFrame;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final entry = state.moves.firstOrNull;
    final frame = entry == null
        ? null
        : Rect.fromCenter(
            center: Offset(entry.toX, entry.toY),
            width: settings.size.width / entry.toZoom,
            height: settings.size.height / entry.toZoom,
          );
    return ColoredBox(
      color: colors.surfaceContainerLowest,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: LayoutBuilder(
          builder: (context, area) => Column(
            children: [
              if (area.maxHeight > 180)
                Row(
                  children: [
                    const Icon(Icons.crop_free, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: AppText(
                        (moving
                            ? context.l10n.motionPreviewNotSaved
                            : context.l10n.videoFramingEditorGuide),
                      ),
                    ),
                  ],
                ),
              if (area.maxHeight > 180) const SizedBox(height: 12),
              Expanded(
                child: Center(
                  child: AspectRatio(
                    aspectRatio: settings.size.aspectRatio,
                    child: RepaintBoundary(
                      child: renderer != null && state.plan != null
                          ? CustomPaint(
                              key: const ValueKey('focus-canvas'),
                              painter: FocusCanvas(
                                renderer: renderer!,
                                settings: settings,
                                plan: state.plan!,
                                clock: clock,
                                moving: moving,
                                frame: frame,
                                accent: colors.primary,
                              ),
                            )
                          : Center(
                              child: AppText(
                                context.l10n.adjustTimingSeeFraming,
                              ),
                            ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (context, constraints) {
                  final roomy = constraints.maxWidth >= 420;

                  return Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Tooltip(
                        message: context.l10n.previewMotion,
                        child: roomy
                            ? AppButton.primaryIcon(
                                onPressed: onPlay,
                                icon: const Icon(Icons.play_arrow),
                                label: AppText(context.l10n.previewMotion),
                              )
                            : AppIconButton.filledTonal(
                                onPressed: onPlay,
                                icon: const Icon(Icons.play_arrow),
                              ),
                      ),
                      const SizedBox(width: 8),
                      Tooltip(
                        message: context.l10n.showFraming,
                        child: roomy
                            ? AppButton.secondaryIcon(
                                onPressed: onShowFrame,
                                icon: const Icon(Icons.crop_free),
                                label: AppText(context.l10n.showFraming),
                              )
                            : AppIconButton(
                                onPressed: onShowFrame,
                                icon: const Icon(Icons.crop_free),
                              ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: ValueListenableBuilder<double>(
                          valueListenable: clock,
                          builder: (_, t, _) => AppText(
                            '${(moving ? t : state.effect.end).toStringAsFixed(2)} ${context.l10n.secondsUnit}',
                            textDirection: TextDirection.ltr,
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
