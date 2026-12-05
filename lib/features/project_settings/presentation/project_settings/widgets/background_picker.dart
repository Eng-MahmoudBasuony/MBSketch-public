import '../../../../../l10n/app_strings.dart';

import 'package:flutter/material.dart';

import '../../../../../core/document/domain/project.dart';
import '../../../../../core/rendering/board_background_painter.dart';
import '../../../../../core/rendering/parchment_background.dart';
import '../../../../design_system/presentation/typography/app_text.dart';

enum BackgroundTileStyle { card, swatch }

class BackgroundPicker extends StatelessWidget {
  const BackgroundPicker({
    super.key,
    required this.settings,
    required this.onChanged,
    this.showTitle = true,
    this.backgrounds = BoardBackground.values,
    this.tileWidth = 96,
    this.tileHeight = 42,
    this.labels = const {},
    this.textDirection,
    this.tileStyle = BackgroundTileStyle.card,
  });
  final bool showTitle;
  final BackgroundTileStyle tileStyle;
  final TextDirection? textDirection;
  final List<BoardBackground> backgrounds;
  final Map<BoardBackground, String> labels;
  final double tileWidth, tileHeight;
  final ProjectSettings settings;
  final ValueChanged<BoardBackground> onChanged;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showTitle)
          AppText(
            context.l10n.drawingBackground,
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
        if (showTitle) const SizedBox(height: 8),
        Wrap(
          textDirection: textDirection,
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final background in backgrounds)
              Semantics(
                selected: settings.boardBackground == background,
                button: true,
                label: context.localizeMessage(
                  labels[background] ?? background.label,
                ),
                child: InkWell(
                  onTap: () => onChanged(background),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    width: tileWidth,
                    padding: tileStyle == BackgroundTileStyle.swatch
                        ? EdgeInsets.zero
                        : const EdgeInsets.all(4),
                    decoration: tileStyle == BackgroundTileStyle.swatch
                        ? null
                        : BoxDecoration(
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              width: 2,
                              color: settings.boardBackground == background
                                  ? colors.primary
                                  : colors.outlineVariant,
                            ),
                          ),
                    child: Column(
                      children: [
                        Container(
                          padding: tileStyle == BackgroundTileStyle.swatch
                              ? const EdgeInsets.all(4)
                              : EdgeInsets.zero,
                          decoration: tileStyle == BackgroundTileStyle.swatch
                              ? BoxDecoration(
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    width: 2,
                                    color:
                                        settings.boardBackground == background
                                        ? colors.primary
                                        : colors.outlineVariant,
                                  ),
                                )
                              : null,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: Directionality(
                              textDirection:
                                  textDirection ?? Directionality.of(context),
                              child: Stack(
                                textDirection: textDirection,
                                children: [
                                  if (background == BoardBackground.parchment)
                                    FutureBuilder<void>(
                                      future:
                                          ParchmentBackground.ensureLoaded(),
                                      builder: (context, snapshot) =>
                                          CustomPaint(
                                            size: Size(
                                              tileWidth - 8,
                                              tileHeight,
                                            ),
                                            painter: _BackgroundPreview(
                                              settings.copyWith(
                                                boardBackground: background,
                                              ),
                                              imageReady:
                                                  snapshot.connectionState ==
                                                  ConnectionState.done,
                                            ),
                                          ),
                                    )
                                  else
                                    CustomPaint(
                                      size: Size(tileWidth - 8, tileHeight),
                                      painter: _BackgroundPreview(
                                        settings.copyWith(
                                          boardBackground: background,
                                        ),
                                      ),
                                    ),
                                  if (settings.boardBackground == background)
                                    PositionedDirectional(
                                      top: 3,
                                      end: 3,
                                      child: Container(
                                        decoration: BoxDecoration(
                                          color: colors.primary,
                                          shape: BoxShape.circle,
                                        ),
                                        padding: const EdgeInsets.all(2),
                                        child: Icon(
                                          Icons.check_rounded,
                                          size: 14,
                                          color: colors.onPrimary,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        SizedBox(
                          height: tileStyle == BackgroundTileStyle.swatch
                              ? 8
                              : 6,
                        ),
                        AppText(
                          context.localizeMessage(
                            labels[background] ?? background.label,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
        if (settings.isTransparent)
          Padding(
            padding: EdgeInsets.only(top: 8),
            child: AppText(
              context
                  .l10n
                  .checkerboardPreviewGuideOnlyExportProRes4444MovFinalCutPng,
            ),
          ),
        if (settings.boardBackground == BoardBackground.parchment)
          Padding(
            padding: EdgeInsets.only(top: 8),
            child: AppText(
              context.l10n.paperFillsCanvasArtworkKeepsOriginalColors,
            ),
          ),
      ],
    );
  }
}

class _BackgroundPreview extends CustomPainter {
  const _BackgroundPreview(this.settings, {this.imageReady = false});
  final bool imageReady;
  final ProjectSettings settings;
  @override
  void paint(Canvas canvas, Size size) {
    if (settings.isTransparent) {
      BoardBackgroundPainter.checkerboard(canvas, size);
    } else {
      BoardBackgroundPainter.paint(canvas, size, settings);
    }
  }

  @override
  bool shouldRepaint(_BackgroundPreview old) =>
      old.settings != settings || old.imageReady != imageReady;
}
