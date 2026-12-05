import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../../../core/generation/domain/studio_design.dart';
import '../../../domain/design_profile.dart';
import '../design_profiles_dialog.dart';
import '../design_profile_label.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/typography/app_text.dart';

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
      AppButton.secondaryIcon(
        icon: const Icon(Icons.palette_outlined),
        label: AppText(context.l10n.designProfiles),
        onPressed: !enabled
            ? null
            : () => onSelect(() => showDesignProfiles(context, design)),
      ),
      if (profile != null) ...[
        AppText(designProfileLabel(context, profile!)),
        if (onClear != null)
          AppButton.text(
            onPressed: enabled ? onClear : null,
            child: AppText(context.l10n.clearNextPlanProfile),
          ),
        AppText(
          context
              .l10n
              .profileSelectedNextPlanExistingArtworkManualEditsUnchanged,
        ),
      ],
    ],
  );
}
