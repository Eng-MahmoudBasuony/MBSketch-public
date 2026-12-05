import 'package:flutter/material.dart';

import '../../../../../core/document/domain/project.dart';
import '../../../../../core/rendering/renderer.dart';
import '../../../../../core/rendering/timeline.dart';
import '../../../../../core/rendering/board_background_painter.dart';
import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/typography/app_text.dart';

/// Borrows the editor's loaded artwork/scene plan. A draft changes only the
/// settings wrapper; no artwork loading or scene planning occurs on field edits.
class ProjectSettingsPreview extends StatefulWidget {
  const ProjectSettingsPreview({
    super.key,
    required this.project,
    required this.settings,
    required this.plan,
    required this.renderer,
    required this.sceneId,
  });
  final DoodleProject project;
  final ProjectSettings settings;
  final ProjectPlan? plan;
  final DoodleRenderer renderer;
  final String sceneId;
  @override
  State<ProjectSettingsPreview> createState() => _ProjectSettingsPreviewState();
}

class _ProjectSettingsPreviewState extends State<ProjectSettingsPreview> {
  ProjectPlan? _draftPlan;
  @override
  void initState() {
    super.initState();
    prepare();
  }

  @override
  void didUpdateWidget(ProjectSettingsPreview old) {
    super.didUpdateWidget(old);
    if (old.settings != widget.settings ||
        old.plan != widget.plan ||
        old.project != widget.project ||
        old.renderer != widget.renderer) {
      prepare();
    }
  }

  void prepare() {
    final plan = widget.plan;
    _draftPlan = plan == null
        ? null
        : ProjectPlan(
            widget.project.copyWith(settings: widget.settings),
            plan.segments,
            plan.duration,
          );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), colors = theme.colorScheme;
    final draftPlan = _draftPlan;
    final settings = widget.settings;
    final renderer = widget.renderer;
    final sceneId = widget.sceneId;
    Widget line(String label, String value, {bool numeric = true}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
      child: Row(
        children: [
          AppText(
            context.localizeMessage(label),
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          const Spacer(),
          AppText(
            value,
            textDirection: numeric
                ? TextDirection.ltr
                : Directionality.of(context),
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
    final ratio = settings.outputSize.aspectRatio;
    final w = settings.outputSize.width.round(),
        h = settings.outputSize.height.round();
    final divisor = w.gcd(h);
    final ratioLabel = '${w ~/ divisor}:${h ~/ divisor}';
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
            child: AppText(
              context.l10n.boardPreview,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(height: 32),
          LayoutBuilder(
            builder: (context, box) {
              final width = box.maxWidth < 280 * ratio
                  ? box.maxWidth
                  : 280 * ratio;
              return Center(
                child: SizedBox(
                  width: width,
                  height: width / ratio,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: RepaintBoundary(
                      child: CustomPaint(
                        painter: draftPlan == null
                            ? _EmptyBoard(settings)
                            : ScenePainter(
                                renderer: renderer,
                                plan: draftPlan,
                                time: 0,
                                editorSceneId: sceneId,
                              ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.center,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(5),
              ),
              child: AppText(
                ratioLabel,
                textDirection: TextDirection.ltr,
                style: theme.textTheme.labelSmall,
              ),
            ),
          ),
          const SizedBox(height: 24),
          line(
            'Resolution',
            '${settings.outputSize.width.round()} × ${settings.outputSize.height.round()}',
          ),
          const Divider(height: 1),
          line('Frames', '${settings.videoRate.label} fps'),
          const Divider(height: 1),
          line(
            'Background',
            context.localizeMessage(settings.boardBackground.label),
            numeric: false,
          ),
          const Divider(height: 1),
          const SizedBox(height: 18),
          AppText(
            context.l10n.changesAppearHereBeforeApplying,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyBoard extends CustomPainter {
  _EmptyBoard(this.settings);
  final ProjectSettings settings;
  @override
  void paint(Canvas canvas, Size size) {
    if (settings.isTransparent) {
      BoardBackgroundPainter.checkerboard(canvas, size);
    }
    BoardBackgroundPainter.paint(canvas, size, settings);
  }

  @override
  bool shouldRepaint(_EmptyBoard old) => old.settings != settings;
}
