import '../../../design_system/presentation/feedback/app_feedback.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../l10n/app_strings.dart';
import '../../../design_system/presentation/buttons/app_button.dart';
import '../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../design_system/presentation/typography/app_text.dart';

const svgGuideSections = <(String, String)>[
  (
    "True vector artwork",
    "Use paths and vector shapes, not embedded PNG or JPG images. Renaming an image to SVG does not create drawable paths.",
  ),
  (
    "One path per pen stroke",
    "Keep line art as centerline paths with stroke and fill=\"none\" where no fill is needed. Do not expand pen strokes into filled outlines: the pen may trace both edges instead of drawing one stroke. Check auto-traced images for this problem.",
  ),
  (
    "Order and direction",
    "Arrange SVG elements in the intended drawing order while preserving visual stacking. Choose each path start and direction deliberately; separate strokes that need a pen lift. Layer names alone do not control animation.",
  ),
  (
    "Smooth, efficient curves",
    "Use smooth curves with only enough points to preserve the shape. Remove duplicate paths, stray points and accidental tiny segments. No single point count or file size guarantees quality.",
  ),
  (
    "Clean color regions",
    "Close intended color regions and set fill and fill-rule to preserve holes. Prefer flat colors for predictable results. Avoid duplicating shared boundaries, which can make the pen trace them again.",
  ),
  (
    "Canvas and margins",
    "Provide a valid viewBox and positive, proportional dimensions. Leave room for stroke edges without excessive empty margins. Prefer numeric coordinates. A 1000 × 1000 viewBox defines coordinates, not image resolution.",
  ),
  (
    "Simple, self-contained SVG",
    "Keep styles inside the file; prefer explicit fill, stroke and stroke-width. Avoid external resources, blur, shadows, masks and complex clipping for the most predictable drawing. Effects can look different during animation and on completion.",
  ),
  (
    "Text and handwriting",
    "Convert text to paths to preserve its appearance without installed fonts, retaining Arabic shaping and joined letters. Font outlines are not handwriting: natural writing requires the actual letter strokes in writing order.",
  ),
  (
    "Preview at the final size",
    "Check both animation and finished artwork at the intended size and zoom. Adjust the pen width in the app. SVG paths do not need a 300 DPI setting; video sharpness also depends on export resolution and compression.",
  ),
];

const svgGuideColorNote =
    "During drawing, MBSketch follows paths using the pen color and width in project settings. Original SVG colors appear when the element is complete. The SVG alone does not enable gradual hand coloring.";
const svgGuidePromptIntro =
    "Create a complete, valid SVG for: [describe your drawing]. Prepare it for sequential pen drawing in MBSketch using the requirements below. Do not add hidden or duplicate guide paths. Deliver the SVG file.";

String svgGuideText(BuildContext context, {bool forAi = false}) => [
  (forAi
      ? context.localizeMessage(svgGuidePromptIntro)
      : context.l10n.svgDrawingGuide),
  context.localizeMessage(svgGuideColorNote),
  for (final (title, body) in svgGuideSections)
    '${context.localizeMessage(title)}\n${context.localizeMessage(body)}',
].join('\n\n');

class SvgGuideButton extends StatelessWidget {
  const SvgGuideButton({super.key});

  @override
  Widget build(BuildContext context) => AppButton.textIcon(
    onPressed: () => showDialog<void>(
      context: context,
      builder: (_) => const SvgGuideDialog(),
    ),
    icon: const Icon(Icons.help_outline, size: 18),
    label: AppText(context.l10n.svgDrawingGuide),
  );
}

class SvgGuideDialog extends StatelessWidget {
  const SvgGuideDialog({super.key});

  Future<void> _copy(BuildContext context, {bool forAi = false}) async {
    try {
      await Clipboard.setData(
        ClipboardData(text: svgGuideText(context, forAi: forAi)),
      );
      if (!context.mounted) return;
      AppFeedback.show(
        context,
        context.l10n.copiedClipboard,
        kind: FeedbackKind.success,
      );
    } catch (_) {
      if (!context.mounted) return;
      AppFeedback.show(
        context,
        context.l10n.couldNotCopySelectTextCopyItManually,
        kind: FeedbackKind.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppDialog.alert(
      title: AppText(context.l10n.svgDrawingGuide),
      content: SizedBox(
        width: 640,
        child: SingleChildScrollView(
          child: SelectionArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppText(
                  context.l10n.cleanPathsMakeBetterPenAnimation,
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.secondaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppText(
                        context.l10n.howColorsAppear,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: theme.colorScheme.onSecondaryContainer,
                        ),
                      ),
                      const SizedBox(height: 8),
                      AppText(
                        context.localizeMessage(svgGuideColorNote),
                        style: TextStyle(
                          color: theme.colorScheme.onSecondaryContainer,
                        ),
                      ),
                    ],
                  ),
                ),
                for (final (title, body) in svgGuideSections) ...[
                  const SizedBox(height: 20),
                  AppText(
                    context.localizeMessage(title),
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: 6),
                  AppText(context.localizeMessage(body)),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        AppButton.text(
          onPressed: () => Navigator.pop(context),
          child: AppText(context.l10n.close),
        ),
        AppButton.secondaryIcon(
          onPressed: () => _copy(context),
          icon: const Icon(Icons.copy_outlined),
          label: AppText(context.l10n.copyGuide),
        ),
        AppButton.primaryIcon(
          onPressed: () => _copy(context, forAi: true),
          icon: const Icon(Icons.copy),
          label: AppText(context.l10n.copyAiPrompt),
        ),
      ],
    );
  }
}
