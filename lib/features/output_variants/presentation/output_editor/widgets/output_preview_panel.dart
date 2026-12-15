import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/document/domain/output_variant.dart';
import '../../../../../core/document/domain/project.dart';
import '../../../../../core/media/audio_playback.dart';
import '../../../../../core/rendering/artwork.dart';
import '../../../../../core/rendering/timeline.dart';
import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/buttons/app_icon_button.dart';
import '../../../../design_system/presentation/dialog_completion.dart';
import '../../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import '../../../../segment_preview/presentation/preview_range/widgets/project_plan_preview.dart';

/// The inline player borrows the session audio. A full-screen route owns
/// a separate player until the preview is removed from the widget tree.
class OutputPreviewPanel extends StatefulWidget {
  const OutputPreviewPanel({
    super.key,
    required this.scenes,
    required this.sourcePlan,
    required this.variant,
    required this.plan,
    required this.art,
    required this.audio,
    required this.selectedScene,
    required this.onSelect,
  });
  final List<Scene> scenes;
  final ProjectPlan sourcePlan;
  final OutputVariant variant;
  final Future<ProjectPlan> plan;
  final ArtworkStore art;
  final AudioPlayback audio;
  final int? selectedScene;
  final ValueChanged<int> onSelect;
  @override
  State<OutputPreviewPanel> createState() => _OutputPreviewPanelState();
}

class _OutputPreviewPanelState extends State<OutputPreviewPanel> {
  int previewEpoch = 0;
  bool _opening = false;

  double get _fraction {
    final index = widget.selectedScene;
    if (index == null) return 1;
    return widget.sourcePlan.segments[index].contentStart /
        widget.sourcePlan.duration;
  }

  Future<void> _showFullscreen() async {
    if (_opening) return;
    _opening = true;
    try {
      final plan = widget.plan;
      setState(() => previewEpoch++);
      await widget.audio.pause();
      if (!mounted ||
          widget.plan != plan ||
          ModalRoute.isCurrentOf(context) == false) {
        return;
      }
      final fraction = _fraction;
      final artwork = widget.art;
      final aspect = widget.variant.size.aspectRatio;
      final audio = AudioPlayback();
      try {
        final navigator = Navigator.of(context, rootNavigator: true);
        final route = DialogRoute<void>(
          context: context,
          themes: InheritedTheme.capture(from: context, to: navigator.context),
          builder: (ctx) => AppDialog.fullscreen(
            child: Column(
              children: [
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: AppIconButton(
                    tooltip: ctx.l10n.close,
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (ctx, constraints) => Center(
                      child: SizedBox(
                        width: math.max(
                          0,
                          math.min(
                            constraints.maxWidth - 32,
                            (constraints.maxHeight - 80) * aspect,
                          ),
                        ),
                        child: ProjectPlanPreview(
                          plan: plan,
                          artworks: artwork,
                          audio: audio,
                          initialFraction: fraction,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
        await waitForDialogCompletion(route, navigator.push(route));
      } finally {
        await audio.dispose();
      }
    } finally {
      _opening = false;
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final entry in widget.scenes.indexed.where(
            (e) => e.$2.graphics.isNotEmpty,
          ))
            ChoiceChip(
              label: AppText(entry.$2.name),
              selected: widget.selectedScene == entry.$1,
              onSelected: (_) => widget.onSelect(entry.$1),
            ),
        ],
      ),
      Center(
        child: SizedBox(
          width: math.min(
            740,
            320 * widget.variant.width / widget.variant.height,
          ),
          height: 380,
          child: ProjectPlanPreview(
            key: ValueKey(previewEpoch),
            plan: widget.plan,
            artworks: widget.art,
            audio: widget.audio,
            initialFraction: _fraction,
          ),
        ),
      ),
      AppButton.textIcon(
        icon: const Icon(Icons.fullscreen),
        label: AppText(context.l10n.openLargerPreview),
        onPressed: _showFullscreen,
      ),
    ],
  );
}
