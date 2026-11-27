import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../domain/project.dart';
import '../../../infrastructure/project_store.dart';
import '../../../l10n/app_strings.dart';
import '../../script_studio/domain/studio_design.dart';
import '../application/design_profile_draft_cubit.dart';
import '../application/design_profiles_cubit.dart';
import '../domain/design_profile.dart';
import '../infrastructure/design_profiles_store.dart';
import '../infrastructure/default_design_profile.dart';
import 'design_profile_label.dart';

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
  Widget build(BuildContext context) =>
      BlocBuilder<DesignProfilesCubit, DesignProfilesState>(
        bloc: catalog,
        builder: (context, state) => AlertDialog(
          title: Text(context.tr('Design profiles')),
          content: SizedBox(
            width: 560,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.tr(
                      'Profiles include fonts, drawing style and AI reference images. Using a profile affects the next plan; existing artwork and manual edits stay unchanged.',
                    ),
                  ),
                  if (state.loading || state.saving)
                    const LinearProgressIndicator(),
                  if (state.failed)
                    Text(
                      context.tr(
                        'Could not load or save profiles. Your saved catalog was kept.',
                      ),
                    ),
                  if (!state.loaded && !state.loading)
                    TextButton(
                      onPressed: catalog.load,
                      child: Text(context.tr('Retry')),
                    ),
                  for (final profile in state.profiles)
                    ListTile(
                      title: Text(designProfileLabel(context, profile)),
                      subtitle: Text(
                        '${profile.references.length} / $designReferenceLimit',
                      ),
                      leading: profile.references.isEmpty
                          ? const Icon(Icons.palette_outlined)
                          : Image.memory(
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
                          IconButton(
                            tooltip: context.tr('Edit'),
                            icon: const Icon(Icons.edit_outlined),
                            onPressed: state.saving
                                ? null
                                : () => _edit(context, profile),
                          ),
                          IconButton(
                            tooltip: context.tr('Delete'),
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
            TextButton(
              onPressed:
                  state.loaded &&
                      !state.saving &&
                      state.profiles.length < designProfileLimit
                  ? () => _edit(
                      context,
                      DesignProfile(
                        id: newId(),
                        name: context.tr('New profile'),
                        design: design,
                      ),
                    )
                  : null,
              child: Text(context.tr('Save current design as profile')),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(context.tr('Close')),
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
            ? Text(
                context.tr(
                  'Could not load the built-in style. Your saved profiles are still available.',
                ),
              )
            : Text(context.tr('Loading default style…'));
      }
      return ListTile(
        title: Text(designProfileLabel(context, preset)),
        subtitle: Text(
          context.tr('Built-in style · {count} references', {
            'count': '${preset.references.length}',
          }),
        ),
        leading: Image.memory(
          preset.references.first.png,
          width: 48,
          height: 48,
          fit: BoxFit.contain,
        ),
        onTap: saving ? null : () => Navigator.pop(context, preset),
        trailing: IconButton(
          tooltip: context.tr('Customize a copy'),
          icon: const Icon(Icons.copy_outlined),
          onPressed: !canCustomize
              ? null
              : () => onCustomize(
                  DesignProfile(
                    id: newId(),
                    name: context.tr('Copy of {name}', {
                      'name': designProfileLabel(context, preset),
                    }),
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
      child: AlertDialog(
        title: Text(context.tr('Edit design profile')),
        content: SizedBox(
          width: 560,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: name,
                  enabled: !state.busy,
                  maxLength: designProfileNameLimit,
                  decoration: InputDecoration(
                    labelText: context.tr('Profile name'),
                  ),
                ),
                DropdownButton<String>(
                  value: state.profile.design.style,
                  items: [
                    DropdownMenuItem(
                      value: classicStudioStyle,
                      child: Text(context.tr('Classic line art')),
                    ),
                    DropdownMenuItem(
                      value: sketchStudioStyle,
                      child: Text(context.tr('Colored sketchnote')),
                    ),
                  ],
                  onChanged: state.busy
                      ? null
                      : (value) {
                          if (value != null) draft.update(style: value);
                        },
                ),
                TextField(
                  controller: direction,
                  enabled: !state.busy,
                  maxLength: designDirectionLimit,
                  minLines: 2,
                  maxLines: 4,
                  decoration: InputDecoration(
                    labelText: context.tr('AI drawing direction'),
                  ),
                ),
                Text(
                  context.tr(
                    'Reference images guide illustration style, not subjects or wording. Vector drawing preserves editable paths; texture requires image generation.',
                  ),
                ),
                if (state.busy) const LinearProgressIndicator(),
                for (final (index, ref) in state.profile.references.indexed)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Image.memory(
                                ref.png,
                                width: 72,
                                height: 72,
                                fit: BoxFit.contain,
                                errorBuilder: (_, _, _) =>
                                    const Icon(Icons.broken_image_outlined),
                              ),
                              const SizedBox(width: 8),
                              Expanded(child: Text(ref.name)),
                              IconButton(
                                tooltip: context.tr('Move up'),
                                onPressed: state.busy || index == 0
                                    ? null
                                    : () => draft.move(index, -1),
                                icon: const Icon(Icons.arrow_upward),
                              ),
                              IconButton(
                                tooltip: context.tr('Move down'),
                                onPressed:
                                    state.busy ||
                                        index ==
                                            state.profile.references.length - 1
                                    ? null
                                    : () => draft.move(index, 1),
                                icon: const Icon(Icons.arrow_downward),
                              ),
                              IconButton(
                                tooltip: context.tr('Delete'),
                                onPressed: state.busy
                                    ? null
                                    : () => draft.remove(index),
                                icon: const Icon(Icons.delete_outline),
                              ),
                            ],
                          ),
                          TextFormField(
                            key: ValueKey(ref.digest),
                            initialValue: ref.note,
                            maxLength: designReferenceNoteLimit,
                            enabled: !state.busy,
                            decoration: InputDecoration(
                              labelText: context.tr(
                                'What to follow from this reference',
                              ),
                            ),
                            onChanged: (value) => draft.note(index, value),
                          ),
                        ],
                      ),
                    ),
                  ),
                TextButton.icon(
                  onPressed:
                      state.busy ||
                          state.profile.references.length >=
                              designReferenceLimit
                      ? null
                      : _add,
                  icon: const Icon(Icons.add_photo_alternate_outlined),
                  label: Text(context.tr('Add AI reference image')),
                ),
                Text(
                  '${state.profile.references.length} / $designReferenceLimit',
                ),
                if (state.failed)
                  Text(
                    context.tr(
                      'Could not save or validate the profile. Your edits are kept. Check the name, images and storage, then retry.',
                    ),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: state.saving ? null : () => Navigator.pop(context),
            child: Text(context.tr('Cancel')),
          ),
          FilledButton(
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
            child: Text(context.tr('Save')),
          ),
        ],
      ),
    ),
  );
}
