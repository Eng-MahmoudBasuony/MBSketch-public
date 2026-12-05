import 'widgets/director_spend_panel.dart';
import '../../../design_profiles/presentation/profiles/widgets/design_profile_picker.dart';
import '../../data/director_generation_services.dart';

import 'dart:async';

import '../../../technical_studio/application/technical_board_composer.dart';
import '../../../technical_studio/application/technical_board_production.dart';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/media/application/audio_file_reader.dart';
import '../../../editor/application/editor_cubit.dart';
import '../../../../core/media/application/waveform_cubit.dart';
import '../../../../core/media/audio_playback.dart';
import '../../../../core/platform/file_picker_memory.dart';
import '../../../../l10n/app_strings.dart';
import '../../../../core/rendering/timeline.dart';
import '../../../segment_preview/presentation/preview_range/widgets/project_plan_preview.dart';
import '../../../scene_sync/data/speech_engine.dart';
import '../../../script_studio/application/studio_cubit.dart';
import '../../../script_studio/data/studio_preferences.dart';
import '../../../script_studio/data/studio_repository.dart';
import '../../../reference_studio/data/reference_services.dart';
import '../../../reference_studio/application/reference_production.dart';
import '../../application/director_artwork_revision.dart';
import '../../domain/director_reference.dart';
import 'director_cubit.dart';
import '../../domain/director_protocol.dart';
import '../../application/project_director_tools.dart';
import '../../data/director_repository.dart';
import '../../data/director_backup.dart';
import '../../data/director_preparation.dart';
import '../../../design_system/presentation/buttons/app_button.dart';
import '../../../design_system/presentation/buttons/app_icon_button.dart';
import '../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../design_system/presentation/feedback/app_progress_indicator.dart';
import '../../../design_system/presentation/fields/app_text_field.dart';
import '../../../design_system/presentation/images/app_image.dart';
import '../../../design_system/presentation/typography/app_selectable_text.dart';
import '../../../design_system/presentation/typography/app_text.dart';

/// Composition owns the dedicated conversation resources. The editor, artwork
/// store and native action callbacks remain borrowed and are never disposed here.
Future<void> openVideoDirector(
  BuildContext context, {
  required EditorCubit editor,
  required FilePickerMemory picker,
  required Future<bool> Function() save,
  required Future<void> Function() export,
}) async {
  final projectId = editor.state.project.id;
  final repository = await createStudioRepository();
  final sessions = await createDirectorRepository();
  final backups = await createDirectorBackupStore();
  final preparations = await createDirectorPreparationRepository();
  final services = await createDirectorGenerationServices(projectId);
  final ai = services.planner, imageAi = services.images;
  final speech = createSpeechTimingEngine();
  final previewAudio = AudioPlayback();
  final studio = StudioCubit(
    repository: repository,
    ai: ai,
    preferences: PreferencesStudioStore(),
    projectId: '$projectId:video-director',
    size: editor.state.project.settings.size,
    artworks: editor.artworks,
  );
  final tools = ProjectDirectorTools(
    editor: editor,
    studio: studio,
    speech: speech,
    waveforms: WaveformRepository(),
    save: save,
    export: export,
    backups: backups,
    preparations: preparations,
    spending: services.spending,
    visualProduction: ReferenceProduction(
      generationSessions: services.generationSessions,
      generationDrafts: services.generationDrafts,
      generationScope: 'director:$projectId:production',
      planner: ai,
      images: imageAi,
      vectorizer: createReferenceVectorizer(),
      technical: TechnicalBoardProduction(
        ai,
        TechnicalBoardComposer(editor.artworks),
      ),
    ),
    artworkRevision: DirectorArtworkRevision(
      ai,
      editor.artworks,
      images: imageAi,
      generationSessions: services.generationSessions,
      generationScope: 'director:$projectId:artwork',
    ),
  );
  final director = DirectorCubit(
    projectId: projectId,
    ai: ai,
    tools: tools,
    repository: sessions,
    model: () => studio.state.model,
    effort: () => studio.state.effort,
    spending: services.spending,
  );
  try {
    if (!context.mounted || editor.state.project.id != projectId) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => VideoDirectorDialog(
        director: director,
        studio: studio,
        editor: editor,
        picker: picker,
        audio: previewAudio,
      ),
    );
  } finally {
    await director.close();
    await imageAi.close();
    await previewAudio.dispose();
    await speech.close();
    await studio.close();
    await services.spending.close();
  }
}

class VideoDirectorDialog extends StatefulWidget {
  const VideoDirectorDialog({
    super.key,
    required this.director,
    required this.studio,
    required this.editor,
    required this.picker,
    required this.audio,
  });
  final DirectorCubit director;
  final StudioCubit studio;
  final EditorCubit editor;
  final FilePickerMemory picker;
  final AudioPlayback audio;
  @override
  State<VideoDirectorDialog> createState() => _VideoDirectorDialogState();
}

class _VideoDirectorDialogState extends State<VideoDirectorDialog> {
  final input = TextEditingController();
  String? importError;
  @override
  void initState() {
    super.initState();
    if (!widget.studio.state.loaded) unawaited(widget.studio.load());
    unawaited(widget.director.load());
  }

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  Future<void> _attach() async {
    try {
      final files = await widget.picker.pickFiles(
        PickerLocation.audio,
        extensions: ['mp3', 'wav', 'm4a', 'aac', 'ogg', 'flac'],
      );
      if (!mounted || files.isEmpty) return;
      final f = files.first;
      final length = await f.length();
      if (!mounted) return;
      setState(() => importError = null);
      await widget.director.attachRecording(
        SceneAudioFile(f.name, f.readAsBytes, size: length),
      );
    } catch (_) {
      if (mounted) setState(() => importError = 'Unable to import audio.');
    }
  }

  Future<void> _projectAudio() async {
    await widget.director.loadProjectAudio();
    if (!mounted || widget.director.state.error.isNotEmpty) return;
    final use = await showDialog<bool>(
      context: context,
      builder: (context) => BlocBuilder<DirectorCubit, DirectorState>(
        bloc: widget.director,
        builder: (context, state) => AppDialog.alert(
          title: AppText(context.l10n.useProjectAudio),
          content: SizedBox(
            width: directorAudioPickerWidth,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppText(
                  context
                      .l10n
                      .chooseNarrationScenesTimelineOrderRegularCreationKeepsExistingTimingDirectAudio,
                ),
                const SizedBox(height: 12),
                if (state.audioChoices.isEmpty)
                  AppText(
                    context
                        .l10n
                        .noAudibleNarrationFoundProjectAddAudioSceneFirst,
                  ),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        for (final source in state.audioChoices)
                          CheckboxListTile(
                            key: ValueKey(
                              'director-audio-scene-${source.scene.id}',
                            ),
                            value: state.selectedAudioSceneIds.contains(
                              source.scene.id,
                            ),
                            title: AppText(source.scene.name),
                            subtitle: AppText(
                              '${context.l10n.seconds('${source.start.toStringAsFixed(1)}–${(source.start + source.duration).toStringAsFixed(1)}')}\n${source.clips.map((c) => c.clip.name).join(' • ')}',
                            ),
                            onChanged: (value) =>
                                widget.director.selectProjectAudio(
                                  source.scene.id,
                                  value == true,
                                ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            AppButton.text(
              onPressed: () => Navigator.of(context).pop(false),
              child: AppText(context.l10n.cancel),
            ),
            AppButton.primary(
              key: const ValueKey('director-use-selected-audio'),
              onPressed: state.selectedAudioSceneIds.isEmpty
                  ? null
                  : () => Navigator.of(context).pop(true),
              child: AppText(context.l10n.useSelectedAudio),
            ),
          ],
        ),
      ),
    );
    if (use == true && mounted) await widget.director.attachProjectAudio();
  }

  Future<void> _send() async {
    final text = input.text;
    if (text.trim().isEmpty) return;
    input.clear();
    await widget.audio.pause();
    await widget.director.send(text);
  }

  Future<void> _automatic() async {
    final brief = input.text;
    await widget.audio.pause();
    if (!mounted) return;
    final request = context
        .l10n
        .automaticallyDirectSelectedAudioBackUpOriginalRebuildSceneTimingConnectedReference;
    await widget.director.directFromAudio('$request\n$brief', brief);
  }

  Future<void> _attachImage(DirectorImageRole role) async {
    try {
      final files = await widget.picker.pickFiles(
        PickerLocation.image,
        extensions: ['png', 'jpg', 'jpeg'],
      );
      if (!mounted || files.isEmpty) return;
      final file = files.first;
      if (await file.length() > directorImageByteLimit) {
        throw const FormatException('Image too large');
      }
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      setState(() => importError = null);
      await widget.director.attachImage(role, file.name, bytes);
    } catch (_) {
      if (mounted) {
        setState(
          () => importError = 'Could not attach the image. Use a PNG or JPEG up to 10 MB with a visual model.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<DirectorCubit, DirectorState>(
        bloc: widget.director,
        builder: (_, state) => PopScope(
          canPop: !state.busy,
          child: AppDialog.fullscreen(
            child: SafeArea(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        Expanded(
                          child: AppText(
                            context.l10n.videoDirector,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ),
                        if (state.busy)
                          AppButton.textIcon(
                            onPressed: widget.director.stop,
                            icon: const Icon(Icons.stop),
                            label: AppText(context.l10n.stop),
                          ),
                        AppIconButton(
                          key: const ValueKey('director-close'),
                          tooltip: context.l10n.close,
                          onPressed: state.busy
                              ? null
                              : () => Navigator.of(context).pop(),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                  ),
                  _account(state),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (_, constraints) {
                        final chat = _chat(state);
                        if (constraints.maxWidth < directorWideLayout) {
                          return _chat(state, inlinePreview: true);
                        }
                        return Row(
                          children: [
                            Expanded(child: _preview()),
                            const VerticalDivider(width: 1),
                            Expanded(child: chat),
                          ],
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

  Widget _account(
    DirectorState director,
  ) => BlocBuilder<StudioCubit, StudioState>(
    bloc: widget.studio,
    builder: (_, studio) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Wrap(
        spacing: 12,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          AppText(
            studio.connection.signedIn
                ? studio.connection.email
                : context.l10n.signChatGpt,
          ),
          if (!studio.connection.signedIn)
            AppButton.secondary(
              onPressed: director.busy || studio.loginPending
                  ? null
                  : widget.studio.login,
              child: AppText(context.l10n.signChatGpt),
            ),
          if (studio.connection.signedIn)
            DropdownButton<String>(
              key: const ValueKey('director-model'),
              value: studio.model.isEmpty ? null : studio.model,
              items: [
                for (final model in studio.connection.models)
                  DropdownMenuItem(value: model, child: AppText(model)),
              ],
              onChanged: director.busy
                  ? null
                  : (value) {
                      if (value != null) widget.studio.selectModel(value);
                    },
            ),
          if (studio.connection.signedIn &&
              (studio.connection.efforts[studio.model]?.isNotEmpty ?? false))
            DropdownButton<String>(
              value: studio.effort,
              items: [
                for (final effort in studio.connection.efforts[studio.model]!)
                  DropdownMenuItem(
                    value: effort,
                    child: AppText(context.localizeMessage(effort)),
                  ),
              ],
              onChanged: director.busy
                  ? null
                  : (value) {
                      if (value != null) widget.studio.selectEffort(value);
                    },
            ),
          AppIconButton(
            tooltip: context.l10n.reconnect,
            onPressed: director.busy || studio.connecting
                ? null
                : widget.studio.connect,
            icon: const Icon(Icons.refresh),
          ),
          if (widget.director.spending != null)
            DirectorSpendPanel(director: widget.director, state: director),
          if (director.busy || studio.message.isNotEmpty)
            AppText(
              (director.busy
                  ? context.localizeMessage(director.stage)
                  : context.localizeMessage(studio.message)),
            ),
        ],
      ),
    ),
  );

  Widget _preview() =>
      _DirectorPreview(editor: widget.editor, audio: widget.audio);

  Widget _chat(DirectorState state, {bool inlinePreview = false}) => Padding(
    padding: const EdgeInsets.all(16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedButton<DirectorIntent>(
          segments: [
            ButtonSegment(
              value: DirectorIntent.discuss,
              label: AppText(context.l10n.discuss),
            ),
            ButtonSegment(
              value: DirectorIntent.produce,
              label: AppText(context.l10n.createEdit),
            ),
          ],
          selected: {state.intent},
          onSelectionChanged: state.busy
              ? null
              : (values) => widget.director.setIntent(values.single),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<DirectorEditScope>(
          key: const ValueKey('director-edit-scope'),
          isExpanded: true,
          initialValue: state.editScope,
          decoration: InputDecoration(labelText: context.l10n.editScope),
          items: [
            DropdownMenuItem(
              value: DirectorEditScope.request,
              child: AppText(
                context.l10n.elementsNamedShownRequest,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            DropdownMenuItem(
              value: DirectorEditScope.selection,
              child: AppText(context.l10n.selectedElementsOnly),
            ),
            DropdownMenuItem(
              value: DirectorEditScope.scene,
              child: AppText(context.l10n.currentScene),
            ),
          ],
          onChanged: state.busy
              ? null
              : (value) {
                  if (value != null) widget.director.setEditScope(value);
                },
        ),
        if (inlinePreview)
          ExpansionTile(
            title: AppText(context.l10n.videoPreview),
            children: [
              SizedBox(height: directorCompactPreviewHeight, child: _preview()),
            ],
          ),
        Expanded(
          child: LayoutBuilder(
            builder: (_, bodyConstraints) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: ListView.builder(
                    key: const ValueKey('director-conversation'),
                    itemCount: state.session.messages.isEmpty
                        ? 1
                        : state.session.messages.length,
                    itemBuilder: (_, index) {
                      if (state.session.messages.isEmpty) {
                        return AppText(
                          context
                              .l10n
                              .describeVideoPasteScriptAttachRecordingDiscussDirectionAskDirectorCreateIt,
                        );
                      }
                      final m = state.session.messages[index];
                      if (m.role == 'tool' || m.text.isEmpty) {
                        return const SizedBox.shrink();
                      }
                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              AppText.label(
                                (m.role == 'user'
                                    ? context.l10n.you
                                    : context.l10n.videoDirector),
                              ),
                              const SizedBox(height: 6),
                              AppSelectableText(m.text),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                // A profile and an expanded transcript must not push the composer off
                // short/narrow windows. Keep conversation and controls independently
                // scrollable without moving their text controllers or preview state.
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight:
                        bodyConstraints.maxHeight *
                        directorComposerHeightFraction,
                  ),
                  child: SingleChildScrollView(
                    key: const ValueKey('director-composer-scroll'),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (state.recordingName.isNotEmpty)
                          ExpansionTile(
                            title: AppText(
                              context.localizeMessage(state.recordingName),
                            ),
                            subtitle: AppText(
                              state.projectAudio
                                  ? context
                                        .l10n
                                        .projectAudioSelectedDirectAudioBacksUpOriginalRebuildsRangeBetweenChosen
                                  : context
                                        .l10n
                                        .reviewTranscriptBeforeCreatingScenes,
                            ),
                            trailing: AppIconButton(
                              tooltip: context.l10n.removeRecording,
                              onPressed: state.busy
                                  ? null
                                  : widget.director.removeRecording,
                              icon: const Icon(Icons.close),
                            ),
                            children: [
                              ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxHeight: 120,
                                ),
                                child: SingleChildScrollView(
                                  child: AppSelectableText(state.transcript),
                                ),
                              ),
                            ],
                          ),
                        if (widget.director.supportsDesignProfiles)
                          DesignProfilePicker(
                            key: const ValueKey('director-design-profile'),
                            profile: state.session.profile,
                            design:
                                state.session.profile?.design ??
                                widget.studio.state.document.design,
                            enabled: state.loaded && !state.busy,
                            onClear: () => widget.director.setProfile(null),
                            onSelect: (choose) async {
                              final snapshot = widget.director.state.session;
                              final profile = await choose();
                              if (!mounted ||
                                  profile == null ||
                                  widget.director.state.session != snapshot) {
                                return;
                              }
                              await widget.director.setProfile(profile);
                            },
                          ),
                        if (state.references.isNotEmpty)
                          Wrap(
                            spacing: 8,
                            children: [
                              for (final image in state.references)
                                InputChip(
                                  avatar: AppImage.memory(
                                    image.png,
                                    width: directorReferenceThumbnail,
                                    height: directorReferenceThumbnail,
                                    fit: BoxFit.contain,
                                  ),
                                  label: AppText(
                                    '${(image.role == DirectorImageRole.target ? context.l10n.targetScreenshot : context.l10n.styleReference)}: ${image.name}',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  onDeleted: state.busy
                                      ? null
                                      : () => widget.director.removeImage(
                                          image.role,
                                        ),
                                ),
                            ],
                          ),
                        if (state.references.any(
                          (r) => r.role == DirectorImageRole.style,
                        ))
                          AppText(
                            context
                                .l10n
                                .newVideosReuseVisualReferenceStudioTechnicalScenesKeepCodeLabelsEditable,
                          ),
                        if (state.busy) ...[
                          const AppLinearProgressIndicator(),
                          AppText(context.localizeMessage(state.stage)),
                        ],
                        if (state.error.isNotEmpty || importError != null)
                          AppText(
                            context.localizeMessage(importError ?? state.error),
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                        const SizedBox(height: 8),
                        AppTextField(
                          key: const ValueKey('director-input'),
                          controller: input,
                          enabled: state.loaded && !state.busy,
                          minLines: 2,
                          maxLines: 5,
                          maxLength: directorMaxInput,
                          decoration: InputDecoration(
                            border: const OutlineInputBorder(),
                            labelText: context.l10n.messageVideoScript,
                          ),
                        ),
                        Wrap(
                          spacing: 8,
                          children: [
                            PopupMenuButton<DirectorImageRole>(
                              key: const ValueKey('director-attach-image'),
                              enabled: !state.busy && state.loaded,
                              tooltip: context.l10n.attachImage,
                              onSelected: _attachImage,
                              itemBuilder: (_) => [
                                for (final role in DirectorImageRole.values)
                                  PopupMenuItem(
                                    value: role,
                                    child: AppText(
                                      role == DirectorImageRole.target
                                          ? context.l10n.attachTargetScreenshot
                                          : context.l10n.attachStyleReference,
                                    ),
                                  ),
                              ],
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.image_outlined),
                                    const SizedBox(width: 8),
                                    AppText(context.l10n.attachImage),
                                  ],
                                ),
                              ),
                            ),
                            AppButton.secondaryIcon(
                              key: const ValueKey('director-audio'),
                              onPressed:
                                  state.busy ||
                                      !state.loaded ||
                                      !state.speechReady
                                  ? null
                                  : _attach,
                              icon: const Icon(Icons.attach_file),
                              label: AppText(context.l10n.attachRecording),
                            ),
                            if (widget.director.supportsProjectAudio)
                              AppButton.secondaryIcon(
                                key: const ValueKey('director-project-audio'),
                                onPressed:
                                    state.busy ||
                                        !state.loaded ||
                                        !state.speechReady
                                    ? null
                                    : _projectAudio,
                                icon: const Icon(Icons.audio_file_outlined),
                                label: AppText(context.l10n.useProjectAudio),
                              ),
                            if (!state.speechReady)
                              AppButton.secondary(
                                onPressed: state.busy
                                    ? null
                                    : widget.director.prepareSpeech,
                                child: AppText(
                                  context.l10n.downloadSpeechModel574Mb,
                                ),
                              ),
                            BlocBuilder<StudioCubit, StudioState>(
                              bloc: widget.studio,
                              builder: (_, studio) => Tooltip(
                                message: context
                                    .l10n
                                    .saveOriginalBackupThenRebuildNarrationTimingReplaceOldDrawingsCamerasBetween,
                                child: AppButton.secondaryIcon(
                                  key: const ValueKey('director-automatic'),
                                  onPressed:
                                      state.busy ||
                                          !state.loaded ||
                                          studio.busy ||
                                          !studio.connection.signedIn ||
                                          state.recordingName.isEmpty ||
                                          !(state
                                                      .session
                                                      .profile
                                                      ?.references
                                                      .isNotEmpty ==
                                                  true ||
                                              state.references.any(
                                                (r) =>
                                                    r.role ==
                                                    DirectorImageRole.style,
                                              ))
                                      ? null
                                      : _automatic,
                                  icon: const Icon(Icons.auto_awesome),
                                  label: AppText(context.l10n.directAudio),
                                ),
                              ),
                            ),
                            BlocBuilder<StudioCubit, StudioState>(
                              bloc: widget.studio,
                              builder: (_, studio) => AppButton.primaryIcon(
                                key: const ValueKey('director-send'),
                                onPressed:
                                    state.busy ||
                                        !state.loaded ||
                                        !studio.connection.signedIn ||
                                        studio.busy
                                    ? null
                                    : _send,
                                icon: const Icon(Icons.send),
                                label: AppText(context.l10n.send),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

// Leave at least two fifths of the remaining body for conversation. Measuring
// the bounded composer as a non-flex child keeps it anchored at the bottom even
// when its contents are shorter than this limit.
const directorComposerHeightFraction = 3 / 5;
const directorWideLayout = 900.0;
// Fits source names and a scene time range; narrow dialogs use Flutter's constraints.
const directorAudioPickerWidth = 520.0;
const directorCompactPreviewHeight = 280.0;
const directorReferenceThumbnail = 32.0;

/// Keeps the prepared Future stable across chat/account updates. Playback and
/// rendering change only when the editor publishes a different prepared plan.
class _DirectorPreview extends StatefulWidget {
  const _DirectorPreview({required this.editor, required this.audio});
  final EditorCubit editor;
  final AudioPlayback audio;
  @override
  State<_DirectorPreview> createState() => _DirectorPreviewState();
}

class _DirectorPreviewState extends State<_DirectorPreview> {
  late final StreamSubscription<EditorState> subscription;
  ProjectPlan? plan;
  Future<ProjectPlan>? prepared;
  @override
  void initState() {
    super.initState();
    _accept(widget.editor.state);
    subscription = widget.editor.stream.listen((state) {
      if (!mounted || identical(plan, state.plan)) return;
      setState(() => _accept(state));
    });
  }

  void _accept(EditorState state) {
    plan = state.plan;
    prepared = plan == null ? null : Future.value(plan);
  }

  @override
  void dispose() {
    unawaited(subscription.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(16),
    child: prepared == null
        ? const Center(child: AppProgressIndicator())
        : SingleChildScrollView(
            child: ProjectPlanPreview(
              plan: prepared!,
              artworks: widget.editor.artworks,
              audio: widget.audio,
            ),
          ),
  );
}
