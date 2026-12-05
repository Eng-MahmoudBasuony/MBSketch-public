import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/document/domain/project.dart';
import '../../../project_files/data/project_store.dart';
import '../../../../l10n/app_strings.dart';
import '../../../../core/generation/domain/studio_design.dart';
import 'design_profile_draft_cubit.dart';
import 'design_profiles_cubit.dart';
import '../../domain/design_profile.dart';
import '../../data/design_profiles_store.dart';
import '../../data/default_design_profile.dart';
import 'design_profile_label.dart';
import '../../../design_system/presentation/buttons/app_button.dart';
import '../../../design_system/presentation/buttons/app_icon_button.dart';
import '../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../design_system/presentation/feedback/app_progress_indicator.dart';
import '../../../design_system/presentation/fields/app_text_field.dart';
import '../../../design_system/presentation/images/app_image.dart';
import '../../../design_system/presentation/typography/app_text.dart';

Future<DesignProfile?> showDesignProfiles(
  BuildContext context,
  StudioDesign design, {
  DesignProfilesStore? store,
}) async {
  final catalog = DesignProfilesCubit(
    store ?? await createDesignProfilesStore(),
  );
  if (!context.mounted) {
    await catalog.close();
    return null;
  }
  final loading = catalog.load();
  final defaultProfile = loadDefaultDesignProfile();
  unawaited(defaultProfile.then<void>((_) {}, onError: (Object _) {}));
  try {
    return await showDialog<DesignProfile>(
      context: context,
      builder: (_) => DesignProfilesDialog(
        catalog: catalog,
        design: design,
        defaultProfile: defaultProfile,
      ),
    );
  } finally {
    await loading;
    await catalog.close();
  }
}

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
      builder: (_) => _ProfileEditor(profile: profile, persist: catalog.save),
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
                _DefaultStyleChoice(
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

/// The fixed preset loads independently of catalog I/O. A missing bundled
/// asset cannot delay or prevent editing the user's existing saved profiles.
class _DefaultStyleChoice extends StatelessWidget {
  const _DefaultStyleChoice({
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

class _ProfileEditor extends StatefulWidget {
  const _ProfileEditor({required this.profile, required this.persist});
  final Future<bool> Function(DesignProfile) persist;
  final DesignProfile profile;
  @override
  State<_ProfileEditor> createState() => _ProfileEditorState();
}

class _ProfileEditorState extends State<_ProfileEditor> {
  late final draft = DesignProfileDraftCubit(widget.profile);
  late final name = TextEditingController(text: widget.profile.name);
  late final direction = TextEditingController(text: widget.profile.direction);
  @override
  void dispose() {
    draft.close();
    name.dispose();
    direction.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final selected = await pickBytes(['png', 'jpg', 'jpeg']);
    if (!mounted || selected == null) return;
    final label = selected.$1.split(RegExp(r'[/\\]')).last;
    await draft.add(
      label.length > designProfileNameLimit
          ? label.substring(0, designProfileNameLimit)
          : label,
      selected.$2,
    );
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<DesignProfileDraftCubit, DesignProfileDraftState>(
    bloc: draft,
    builder: (context, state) => PopScope(
      canPop: !state.saving,
      child: AppDialog.alert(
        title: AppText(context.l10n.editDesignProfile),
        content: SizedBox(
          width: 560,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppTextField(
                  controller: name,
                  enabled: !state.busy,
                  maxLength: designProfileNameLimit,
                  decoration: InputDecoration(
                    labelText: context.l10n.profileName,
                  ),
                ),
                DropdownButton<String>(
                  value: state.profile.design.style,
                  items: [
                    DropdownMenuItem(
                      value: classicStudioStyle,
                      child: AppText(context.l10n.classicLineArt),
                    ),
                    DropdownMenuItem(
                      value: sketchStudioStyle,
                      child: AppText(context.l10n.coloredSketchnote),
                    ),
                  ],
                  onChanged: state.busy
                      ? null
                      : (value) {
                          if (value != null) draft.update(style: value);
                        },
                ),
                AppTextField(
                  controller: direction,
                  enabled: !state.busy,
                  maxLength: designDirectionLimit,
                  minLines: 2,
                  maxLines: 4,
                  decoration: InputDecoration(
                    labelText: context.l10n.aiDrawingDirection,
                  ),
                ),
                AppText(
                  context
                      .l10n
                      .referenceImagesGuideIllustrationStyleNotSubjectsWordingVectorDrawingPreservesEditable,
                ),
                if (state.busy) const AppLinearProgressIndicator(),
                for (final (index, ref) in state.profile.references.indexed)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              AppImage.memory(
                                ref.png,
                                width: 72,
                                height: 72,
                                fit: BoxFit.contain,
                                errorBuilder: (_, _, _) =>
                                    const Icon(Icons.broken_image_outlined),
                              ),
                              const SizedBox(width: 8),
                              Expanded(child: AppText(ref.name)),
                              AppIconButton(
                                tooltip: context.l10n.moveUp,
                                onPressed: state.busy || index == 0
                                    ? null
                                    : () => draft.move(index, -1),
                                icon: const Icon(Icons.arrow_upward),
                              ),
                              AppIconButton(
                                tooltip: context.l10n.moveDown,
                                onPressed:
                                    state.busy ||
                                        index ==
                                            state.profile.references.length - 1
                                    ? null
                                    : () => draft.move(index, 1),
                                icon: const Icon(Icons.arrow_downward),
                              ),
                              AppIconButton(
                                tooltip: context.l10n.delete,
                                onPressed: state.busy
                                    ? null
                                    : () => draft.remove(index),
                                icon: const Icon(Icons.delete_outline),
                              ),
                            ],
                          ),
                          AppTextField.form(
                            key: ValueKey(ref.digest),
                            initialValue: ref.note,
                            maxLength: designReferenceNoteLimit,
                            enabled: !state.busy,
                            decoration: InputDecoration(
                              labelText: context.l10n.whatFollowReference,
                            ),
                            onChanged: (value) => draft.note(index, value),
                          ),
                        ],
                      ),
                    ),
                  ),
                AppButton.textIcon(
                  onPressed:
                      state.busy ||
                          state.profile.references.length >=
                              designReferenceLimit
                      ? null
                      : _add,
                  icon: const Icon(Icons.add_photo_alternate_outlined),
                  label: AppText(context.l10n.addAiReferenceImage),
                ),
                AppText(
                  '${state.profile.references.length} / $designReferenceLimit',
                ),
                if (state.failed)
                  AppText(
                    context
                        .l10n
                        .couldNotSaveValidateProfileEditsKeptCheckNameImagesStorageThen,
                  ),
              ],
            ),
          ),
        ),
        actions: [
          AppButton.text(
            onPressed: state.saving ? null : () => Navigator.pop(context),
            child: AppText(context.l10n.cancel),
          ),
          AppButton.primary(
            onPressed: state.busy
                ? null
                : () async {
                    if (draft.update(
                      name: name.text,
                      direction: direction.text,
                    )) {
                      final saved = await draft.submit(widget.persist);
                      if (context.mounted && saved) {
                        Navigator.pop(context, draft.state.profile);
                      }
                    }
                  },
            child: AppText(context.l10n.save),
          ),
        ],
      ),
    ),
  );
}
