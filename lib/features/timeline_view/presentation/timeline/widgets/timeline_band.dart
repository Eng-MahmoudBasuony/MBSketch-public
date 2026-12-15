import 'package:flutter/material.dart';

import '../../../../../core/media/waveform_cubit.dart';
import '../../../../../core/rendering/audio_timeline.dart';
import '../../../../scene_audio/presentation/audio_editor/widgets/audio_waveform.dart';
import '../../../../design_system/presentation/theme/timeline_colors.dart';
import '../../../../design_system/presentation/typography/app_text.dart';

/// Shared clip surface for the compact timeline and fitted tracks.
class TimelineBand extends StatelessWidget {
  const TimelineBand(
    this.label,
    this.icon,
    this.tap, {
    super.key,
    this.color,
    this.audio,
    this.compact = false,
    this.music = false,
    this.isSelected = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback tap;
  final Color? color;
  final ({AudioRegion region, WaveformRepository repository})? audio;
  final bool compact, music, isSelected;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Tooltip(
      message: label,
      child: InkWell(
        onTap: tap,
        child: Container(
          decoration: BoxDecoration(
            color: audio != null
                ? TimelineColors.surface(Theme.of(context), music: music)
                : isSelected
                ? colors.primaryContainer
                : color ?? colors.surfaceContainerHigh,
            border: Border.all(
              color: isSelected ? colors.primary : colors.outlineVariant,
            ),
            borderRadius: BorderRadius.circular(3),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: LayoutBuilder(builder: _buildContent),
        ),
      ),
    );
  }

  Widget _buildContent(BuildContext context, BoxConstraints box) {
    final size = compact ? 13.0 : 14.0;
    // A short clip can be only a few pixels wide at the project scale.
    // Retain the tooltip and the original hit target even at that size.
    if (box.maxWidth < size + 4) {
      return FittedBox(
        fit: BoxFit.scaleDown,
        child: Icon(icon, size: size),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ConstrainedBox(
          constraints: BoxConstraints(maxHeight: box.maxHeight),
          child: Row(
            children: [
              Icon(icon, size: size),
              const SizedBox(width: 4),
              Expanded(
                child: AppText(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: compact ? 10 : 11),
                ),
              ),
            ],
          ),
        ),
        if (audio != null)
          Expanded(
            child: AudioWaveform(
              region: audio!.region,
              repository: audio!.repository,
              color: TimelineColors.wave(Theme.of(context), music: music),
            ),
          ),
      ],
    );
  }
}
