import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/feedback/app_progress_indicator.dart';
import '../../../../design_system/presentation/images/app_image.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import '../text_editor_cubit.dart';

class TextPreviewPanel extends StatelessWidget {
  const TextPreviewPanel({super.key, required this.state});
  final TextEditorState state;
  @override
  Widget build(BuildContext context) {
    final preview = state.preview;
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppText.title(context.l10n.livePreview),
        const SizedBox(height: 8),
        AppText(context.l10n.sameOutlinesUsedOnCanvasExport),
        const SizedBox(height: 16),
        Container(
          height: 220,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: state.graphic.color == 0xffffffff
                ? colors.inverseSurface
                : Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: colors.outline.withValues(alpha: .3)),
          ),
          child: Center(
            child: state.busy
                ? const AppProgressIndicator()
                : preview != null
                ? AppImage.memory(
                    preview.png,
                    fit: BoxFit.contain,
                    gaplessPlayback: false,
                  )
                : AppText(
                    switch (state.error) {
                      final String legacyUiMessage => context.localizeMessage(
                        legacyUiMessage,
                      ),
                      _ => context.l10n.writeTextPreviewIt,
                    },
                    style: TextStyle(
                      color: state.error == null
                          ? Colors.black54
                          : colors.error,
                    ),
                  ),
          ),
        ),
        if (preview != null) ...[
          const SizedBox(height: 8),
          AppText(
            '${preview.size.width.toStringAsFixed(1)} × ${preview.size.height.toStringAsFixed(1)}',
            textDirection: TextDirection.ltr,
            textAlign: TextAlign.center,
          ),
          for (final warning in preview.warnings)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: AppText(
                context.localizeMessage(warning),
                style: TextStyle(color: colors.error),
              ),
            ),
        ],
      ],
    );
  }
}
