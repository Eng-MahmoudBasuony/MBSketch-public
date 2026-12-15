import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/media/audio_playback.dart';
import '../../../../../core/rendering/artwork.dart';
import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/feedback/app_progress_indicator.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import '../../../../segment_preview/presentation/preview_range/widgets/project_plan_preview.dart';
import '../../../domain/sessions/scene_sync_state.dart';

class SceneSyncPreview extends StatelessWidget {
  const SceneSyncPreview({
    super.key,
    required this.state,
    required this.aspectRatio,
    required this.artworks,
    required this.audio,
  });
  final SceneSyncState state;
  final double aspectRatio;
  final ArtworkStore artworks;
  final AudioPlayback audio;

  @override
  Widget build(BuildContext context) => state.busy || state.preview == null
      ? Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (state.busy) const AppProgressIndicator(),
              Padding(
                padding: const EdgeInsets.all(16),
                child: AppText(
                  (state.busy
                      ? context.localizeMessage(state.stage)
                      : context.l10n.analyzeNarrationPrepareEditablePreview),
                ),
              ),
              if (state.downloadingModel)
                AppLinearProgressIndicator(value: state.progress),
            ],
          ),
        )
      : LayoutBuilder(
          builder: (context, constraints) => Center(
            child: SizedBox(
              width: math.min(
                constraints.maxWidth,
                math.max(0, constraints.maxHeight - kMinInteractiveDimension) *
                    aspectRatio,
              ),
              child: RepaintBoundary(
                child: ProjectPlanPreview(
                  key: ValueKey(state.preview),
                  plan: state.preview!,
                  artworks: artworks,
                  audio: audio,
                  initialFraction: 0,
                ),
              ),
            ),
          ),
        );
}
