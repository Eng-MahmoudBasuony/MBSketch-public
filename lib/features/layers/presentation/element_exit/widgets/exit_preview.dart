part of '../element_exit_dialog.dart';

class _ExitPreview extends StatelessWidget {
  const _ExitPreview({
    required this.draft,
    required this.renderer,
    required this.plan,
    required this.playback,
    required this.onToggle,
  });
  final ElementExitCubit draft;
  final DoodleRenderer renderer;
  final ScenePlan plan;
  final AnimationController playback;
  final VoidCallback onToggle;
  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: playback,
      builder: (context, _) {
        final time = playback.value * plan.duration;
        return Column(
          children: [
            AspectRatio(
              aspectRatio: draft.sourceProject.settings.size.aspectRatio,
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _ExitPreviewPainter(
                    renderer,
                    draft.sourceProject.settings,
                    plan,
                    time,
                  ),
                ),
              ),
            ),
            Slider(
              value: playback.value,
              onChanged: (v) {
                playback.stop();
                playback.value = v;
              },
            ),
            AppText(context.l10n.previewTimeS(time.toStringAsFixed(2))),
            AppButton.textIcon(
              icon: Icon(playback.isAnimating ? Icons.pause : Icons.play_arrow),
              label: AppText(
                (playback.isAnimating ? context.l10n.pause : context.l10n.play),
              ),
              onPressed: plan.duration <= 0 ? null : onToggle,
            ),
          ],
        );
      },
    );
  }
}
