import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/typography/app_text.dart';

/// Shared gain display/input. The caller owns validation and draft/commit policy.
class AudioVolumeControl extends StatelessWidget {
  const AudioVolumeControl({
    super.key,
    required this.volume,
    required this.onChanged,
  });
  final double volume;
  final ValueChanged<double>? onChanged;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(
        volume == 0 ? Icons.volume_off_outlined : Icons.volume_up_outlined,
        size: 22,
      ),
      Expanded(
        child: Semantics(
          label: context.l10n.audioVolume,
          child: Slider(
            value: volume.clamp(0, 1),
            onChanged: onChanged,
            label: '${(volume * 100).round()}%',
            semanticFormatterCallback: (value) => '${(value * 100).round()}%',
          ),
        ),
      ),
      SizedBox(
        width: 48,
        child: AppText(
          '${(volume * 100).round()}%',
          textDirection: TextDirection.ltr,
          textAlign: TextAlign.center,
        ),
      ),
    ],
  );
}
