import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/buttons/app_icon_button.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import '../../../../timeline_view/domain/sessions/playback_scope_cubit.dart';
import '../../../../timeline_view/presentation/timeline/timeline_time_label.dart';

class EditorPlaybackControls extends StatelessWidget {
  const EditorPlaybackControls({
    super.key,
    required this.clock,
    required this.duration,
    required this.mode,
    required this.playing,
    required this.onToggle,
    required this.onStop,
  });

  final ValueListenable<double> clock;
  final double duration;
  final PlaybackScope mode;
  final bool playing;
  final VoidCallback? onToggle;
  final VoidCallback? onStop;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final compact = box.maxWidth < 400;
      final strings = context.l10n;
      final label = playing
          ? strings.pause
          : switch (mode) {
              PlaybackScope.project => strings.playProject,
              PlaybackScope.scene => strings.playScene,
              PlaybackScope.selection => strings.previewSelection,
            };
      return Wrap(
        spacing: 12,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Tooltip(
            message: label,
            child: AppButton.primaryIcon(
              key: const ValueKey('timeline-play'),
              style: FilledButton.styleFrom(
                minimumSize: const Size(180, 44),
                padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 18),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
              onPressed: onToggle,
              icon: Icon(playing ? Icons.pause : Icons.play_arrow, size: 26),
              label: AppText(label),
            ),
          ),
          if (onStop != null)
            AppIconButton(
              tooltip: strings.stopPreviewMenuAction,
              icon: const Icon(Icons.stop, size: 19),
              onPressed: onStop,
              constraints: compact
                  ? const BoxConstraints.tightFor(
                      width: kMinInteractiveDimension,
                      height: kMinInteractiveDimension,
                    )
                  : const BoxConstraints(minWidth: 30, minHeight: 30),
              padding: const EdgeInsets.all(5),
            ),
          SizedBox(
            width: compact ? box.maxWidth : null,
            child: ValueListenableBuilder<double>(
              valueListenable: clock,
              builder: (context, currentTime, _) => AppText.title(
                '${timelineTimeLabel(currentTime)} / ${timelineTimeLabel(duration)}',
                key: const ValueKey('timeline-current-time'),
                textDirection: TextDirection.ltr,
                textAlign: TextAlign.start,
              ),
            ),
          ),
        ],
      );
    },
  );
}
