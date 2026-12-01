import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../../../core/generation/domain/studio_design.dart';
import '../../../domain/design_profile.dart';
import '../design_profiles_dialog.dart';
import '../design_profile_label.dart';

/// Shared catalog entry point. Each host owns its draft and validates whether
/// the returned selection still belongs to that draft before accepting it.
class DesignProfilePicker extends StatelessWidget {
  const DesignProfilePicker({
    super.key,
    required this.profile,
    required this.design,
    required this.enabled,
    required this.onSelect,
    this.onClear,
  });
  final DesignProfile? profile;
  final StudioDesign design;
  final bool enabled;
  final Future<void> Function(Future<DesignProfile?> Function()) onSelect;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 4,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      OutlinedButton.icon(
        icon: const Icon(Icons.palette_outlined),
        label: Text(context.tr('Design profiles')),
        onPressed: !enabled
            ? null
            : () => onSelect(() => showDesignProfiles(context, design)),
      ),
      if (profile != null) ...[
        Text(designProfileLabel(context, profile!)),
        if (onClear != null)
          TextButton(
            onPressed: enabled ? onClear : null,
            child: Text(context.tr('Clear next-plan profile')),
          ),
        Text(
          context.tr(
            'Profile selected for the next plan. Existing artwork and manual edits are unchanged.',
          ),
        ),
      ],
    ],
  );
}
