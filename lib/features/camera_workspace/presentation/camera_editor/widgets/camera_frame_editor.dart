import 'package:flutter/material.dart';

import '../../../../../core/rendering/renderer.dart';
import '../../../../../core/rendering/timeline.dart';

/// Edits camera focus directly on the same vector scene used by playback.
class CameraFrameEditor extends StatelessWidget {
  const CameraFrameEditor({
    super.key,
    required this.plan,
    required this.renderer,
    required this.sceneIndex,
    required this.focus,
    required this.zoom,
    required this.onChanged,
  });
  final ProjectPlan plan;
  final DoodleRenderer renderer;
  final int sceneIndex;
  final Offset focus;
  final double zoom;
  final ValueChanged<Offset> onChanged;
  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: plan.project.settings.size.aspectRatio,
    child: LayoutBuilder(
      builder: (context, box) {
        final size = plan.project.settings.size,
            scale = box.maxWidth / plan.project.settings.size.width;
        final view = Rect.fromCenter(
          center: focus * scale,
          width: size.width / zoom.clamp(.1, 100) * scale,
          height: size.height / zoom.clamp(.1, 100) * scale,
        );
        return GestureDetector(
          onTapDown: (d) => onChanged(d.localPosition / scale),
          onPanUpdate: (d) => onChanged(focus + d.delta / scale),
          child: ClipRect(
            child: Stack(
              fit: StackFit.expand,
              children: [
                CustomPaint(
                  painter: ScenePainter(
                    renderer: renderer,
                    plan: plan,
                    time: 0,
                    editorScene: sceneIndex,
                  ),
                ),
                Positioned.fromRect(
                  rect: view,
                  child: IgnorePointer(
                    child: Container(
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: Theme.of(context).colorScheme.primary,
                          width: 2,
                        ),
                        color: Theme.of(context).colorScheme.primary
                            .withValues(alpha: .08),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: focus.dx * scale - 8,
                  top: focus.dy * scale - 8,
                  child: Icon(
                    Icons.add,
                    size: 16,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}
