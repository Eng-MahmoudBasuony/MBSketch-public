export '../../design_profiles_feature.dart' show showDesignProfiles;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/document/domain/project.dart';
import '../../../../l10n/app_strings.dart';
import '../../../../core/generation/domain/studio_design.dart';
import 'design_profiles_cubit.dart';
import '../../domain/design_profile.dart';
import 'design_profile_label.dart';
import '../../../design_system/presentation/buttons/app_button.dart';
import '../../../design_system/presentation/buttons/app_icon_button.dart';
import '../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../design_system/presentation/feedback/app_progress_indicator.dart';
import '../../../design_system/presentation/images/app_image.dart';
import '../../../design_system/presentation/typography/app_text.dart';
import 'widgets/default_style_choice.dart';
import 'widgets/design_profile_editor.dart';

class DesignProfilesDialog extends StatelessWidget {
  const DesignProfilesDialog({
    super.key,
    required this.catalog,
    required this.design,
    this.defaultProfile,
  });
  final DesignProfilesCubit catalog;
  final StudioDesign design;
  final Future<DesignProfile>? defaultProfile;
  Future<void> _edit(BuildContext context, DesignProfile profile) async {
    await showDialog<DesignProfile>(
      context: context,
      builder: (_) =>
          DesignProfileEditor(profile: profile, persist: catalog.save),
    );
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<DesignProfilesCubit, DesignProfilesState>(
    bloc: catalog,
    builder: (context, state) => AppDialog.alert(
      title: AppText(context.l10n.designProfiles),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppText(
                context
                    .l10n
                    .profilesIncludeFontsDrawingStyleAiReferenceImagesUsingProfileAffectsNext,
              ),
              if (state.loading || state.saving)
                const AppLinearProgressIndicator(),
              if (state.failed)
                AppText(context.l10n.couldNotLoadSaveProfilesSavedCatalogKept),
              if (!state.loaded && !state.loading)
                AppButton.text(
                  onPressed: catalog.load,
                  child: AppText(context.l10n.retry),
                ),
              for (final profile in state.profiles)
                ListTile(
                  title: AppText(designProfileLabel(context, profile)),
                  subtitle: AppText(
                    '${profile.references.length} / $designReferenceLimit',
                  ),
                  leading: profile.references.isEmpty
                      ? const Icon(Icons.palette_outlined)
                      : AppImage.memory(
                          profile.references.first.png,
                          width: 48,
                          height: 48,
                          fit: BoxFit.contain,
                          errorBuilder: (_, _, _) =>
                              const Icon(Icons.broken_image_outlined),
                        ),
                  onTap: state.saving
                      ? null
                      : () => Navigator.pop(context, profile),
                  trailing: Wrap(
                    children: [
                      AppIconButton(
                        tooltip: context.l10n.edit,
                        icon: const Icon(Icons.edit_outlined),
                        onPressed: state.saving
                            ? null
                            : () => _edit(context, profile),
                      ),
                      AppIconButton(
                        tooltip: context.l10n.delete,
                        icon: const Icon(Icons.delete_outline),
                        onPressed: state.saving
                            ? null
                            : () => catalog.remove(profile.id),
                      ),
                    ],
                  ),
                ),
              if (defaultProfile case final preset?)
                DefaultStyleChoice(
                  profile: preset,
                  saving: state.saving,
                  canCustomize:
                      state.loaded &&
                      !state.saving &&
                      state.profiles.length < designProfileLimit,
                  onCustomize: (copy) => _edit(context, copy),
                ),
            ],
          ),
        ),
      ),
      actions: [
        AppButton.text(
          onPressed:
              state.loaded &&
                  !state.saving &&
                  state.profiles.length < designProfileLimit
              ? () => _edit(
                  context,
                  DesignProfile(
                    id: newId(),
                    name: context.l10n.newProfile,
                    design: design,
                  ),
                )
              : null,
          child: AppText(context.l10n.saveCurrentDesignAsProfile),
        ),
        AppButton.text(
          onPressed: () => Navigator.pop(context),
          child: AppText(context.l10n.close),
        ),
      ],
    ),
  );
}
