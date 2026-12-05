import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../../core/document/domain/project.dart';
import '../../../../../l10n/app_strings.dart';
import '../../../domain/design_profile.dart';
import '../design_profile_label.dart';
import '../../../../design_system/presentation/buttons/app_icon_button.dart';
import '../../../../design_system/presentation/images/app_image.dart';
import '../../../../design_system/presentation/typography/app_text.dart';

/// The fixed preset loads independently of catalog I/O. A missing bundled
/// asset cannot delay or prevent editing the user's existing saved profiles.
class DefaultStyleChoice extends StatelessWidget {
  const DefaultStyleChoice({
    super.key,
    required this.profile,
    required this.saving,
    required this.canCustomize,
    required this.onCustomize,
  });
  final Future<DesignProfile> profile;
  final bool saving, canCustomize;
  final Future<void> Function(DesignProfile) onCustomize;

  @override
  Widget build(BuildContext context) => FutureBuilder<DesignProfile>(
    future: profile,
    builder: (context, snapshot) {
      final preset = snapshot.data;
      if (preset == null) {
        return snapshot.hasError
            ? AppText(
                context.l10n.couldNotLoadBuiltStyleSavedProfilesStillAvailable,
              )
            : AppText(context.l10n.loadingDefaultStyle);
      }
      return ListTile(
        title: AppText(designProfileLabel(context, preset)),
        subtitle: AppText(
          context.l10n.builtStyleReferences('${preset.references.length}'),
        ),
        leading: AppImage.memory(
          preset.references.first.png,
          width: 48,
          height: 48,
          fit: BoxFit.contain,
        ),
        onTap: saving ? null : () => Navigator.pop(context, preset),
        trailing: AppIconButton(
          tooltip: context.l10n.customizeCopy,
          icon: const Icon(Icons.copy_outlined),
          onPressed: !canCustomize
              ? null
              : () => onCustomize(
                  DesignProfile(
                    id: newId(),
                    name: context.l10n.copyOfName(
                      designProfileLabel(context, preset),
                    ),
                    design: preset.design,
                    direction: preset.direction,
                    references: preset.references,
                  ),
                ),
        ),
      );
    },
  );
}
