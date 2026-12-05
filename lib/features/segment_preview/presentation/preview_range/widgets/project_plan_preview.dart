import 'dart:async';

import '../../../../../core/media/audio_playback.dart';

import 'package:flutter/material.dart';

import '../../../../../core/rendering/artwork.dart';
import '../../../../../core/rendering/renderer.dart';
import '../../../../../core/rendering/timeline.dart';
import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/buttons/app_icon_button.dart';
import '../../../../design_system/presentation/feedback/app_progress_indicator.dart';
import '../../../../design_system/presentation/typography/app_text.dart';

/// Borrows a prepared plan and artwork store; owns only the visual playback clock.
class ProjectPlanPreview extends StatefulWidget {
  const ProjectPlanPreview({
    super.key,
    required this.plan,
    required this.artworks,
    this.audio,
    this.initialFraction = 1,
  });
  final Future<ProjectPlan> plan;
  final ArtworkStore artworks;
  final AudioPlayback? audio;
  final double initialFraction;
  @override
  State<ProjectPlanPreview> createState() => _ProjectPlanPreviewState();
}

class _ProjectPlanPreviewState extends State<ProjectPlanPreview>
    with SingleTickerProviderStateMixin {
  late final AnimationController controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 1),
    value: widget.initialFraction.clamp(0, 1),
  );
  int _generation = 0;
  ProjectPlan? _playingPlan;
  @override
  void initState() {
    super.initState();
    controller.addListener(() {
      final plan = _playingPlan;
      if (plan == null) return;
      final time = controller.value * plan.duration;
      widget.audio?.updateDrawingGain(time);
      if (controller.isAnimating) {
        unawaited(widget.audio?.updateNarration(plan, time));
      } else if (controller.value >= 1) {
        _playingPlan = null;
        unawaited(widget.audio?.pause());
      }
    });
  }

  Future<void> _toggle(ProjectPlan plan) async {
    final generation = ++_generation;
    if (controller.isAnimating) {
      controller.stop();
      _playingPlan = null;
      await widget.audio?.pause();
    } else {
      if (controller.value >= 1) controller.value = 0;
      await widget.audio?.seek(plan, controller.value * plan.duration, true);
      if (!mounted || generation != _generation) return;
      _playingPlan = plan;
      controller.duration = Duration(
        microseconds: (plan.duration * 1e6).round().clamp(1, 3600000000),
      );
      controller.forward();
    }
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(ProjectPlanPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.plan != widget.plan ||
        oldWidget.artworks != widget.artworks ||
        oldWidget.initialFraction != widget.initialFraction) {
      ++_generation;
      _playingPlan = null;
      unawaited(oldWidget.audio?.pause());
      controller.stop();
      controller.value = widget.initialFraction.clamp(0, 1);
    }
  }

  @override
  void dispose() {
    ++_generation;
    unawaited(widget.audio?.pause());
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<ProjectPlan>(
    future: widget.plan,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return AppText(context.l10n.couldNotPreviewSceneTryRevisingDrawings);
      }
      final plan = snapshot.data;
      if (plan == null) return const Center(child: AppProgressIndicator());
      return AnimatedBuilder(
        animation: controller,
        builder: (context, _) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AspectRatio(
              aspectRatio: plan.project.settings.size.aspectRatio,
              child: ClipRect(
                child: CustomPaint(
                  painter: _PreviewPainter(
                    DoodleRenderer(widget.artworks),
                    plan,
                    controller.value * plan.duration,
                  ),
                ),
              ),
            ),
            Row(
              children: [
                AppIconButton(
                  tooltip: (controller.isAnimating
                      ? context.l10n.pausePreview
                      : context.l10n.previewDrawing),
                  onPressed: () => _toggle(plan),
                  icon: Icon(
                    controller.isAnimating ? Icons.pause : Icons.play_arrow,
                  ),
                ),
                Expanded(
                  child: Slider(
                    value: controller.value,
                    onChanged: (v) {
                      ++_generation;
                      _playingPlan = null;
                      controller.stop();
                      unawaited(
                        widget.audio?.seek(plan, v * plan.duration, false),
                      );
                      controller.value = v;
                    },
                  ),
                ),
                AppText(
                  context.l10n.secondsAbbreviationValue(
                    (controller.value * plan.duration).toStringAsFixed(1),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    },
  );
}

class _PreviewPainter extends CustomPainter {
  const _PreviewPainter(this.renderer, this.plan, this.time);
  final DoodleRenderer renderer;
  final ProjectPlan plan;
  final double time;
  @override
  void paint(Canvas canvas, Size size) =>
      renderer.paintProject(canvas, size, plan, time);
  @override
  bool shouldRepaint(_PreviewPainter oldDelegate) =>
      oldDelegate.plan != plan || oldDelegate.time != time;
}
