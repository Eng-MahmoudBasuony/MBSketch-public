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
        builder: (context, state) => AlertDialog(
          title: const LText('Use project audio'),
          content: SizedBox(
            width: directorAudioPickerWidth,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const LText(
                  'Choose narration scenes in timeline order. Regular creation keeps existing timing. Direct from audio saves an original backup and replaces the range from the first to last chosen recording, including silent drawings and cameras between them. Scenes outside that range are preserved.',
                ),
                const SizedBox(height: 12),
                if (state.audioChoices.isEmpty)
                  const LText(
                    'No audible narration was found in the project. Add audio to a scene first.',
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
                            title: Text(source.scene.name),
                            subtitle: Text(
                              '${context.tr('{time} seconds').replaceAll('{time}', '${source.start.toStringAsFixed(1)}–${(source.start + source.duration).toStringAsFixed(1)}')}\n${source.clips.map((c) => c.clip.name).join(' • ')}',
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
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const LText('Cancel'),
            ),
            FilledButton(
              key: const ValueKey('director-use-selected-audio'),
              onPressed: state.selectedAudioSceneIds.isEmpty
                  ? null
                  : () => Navigator.of(context).pop(true),
              child: const LText('Use selected audio'),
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
    final request = context.tr(
      'Automatically direct the selected audio: back up the original, rebuild scene timing and connected reference-style boards, preserve the original voice and review the result.',
    );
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
          child: Dialog.fullscreen(
            child: SafeArea(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            context.tr('Video director'),
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ),
                        if (state.busy)
                          TextButton.icon(
                            onPressed: widget.director.stop,
                            icon: const Icon(Icons.stop),
                            label: const LText('Stop'),
                          ),
                        IconButton(
                          key: const ValueKey('director-close'),
                          tooltip: context.tr('Close'),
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
          Text(
            studio.connection.signedIn
                ? studio.connection.email
                : context.tr('Sign in with ChatGPT'),
          ),
          if (!studio.connection.signedIn)
            OutlinedButton(
              onPressed: director.busy || studio.loginPending
                  ? null
                  : widget.studio.login,
              child: const LText('Sign in with ChatGPT'),
            ),
          if (studio.connection.signedIn)
            DropdownButton<String>(
              key: const ValueKey('director-model'),
              value: studio.model.isEmpty ? null : studio.model,
              items: [
                for (final model in studio.connection.models)
                  DropdownMenuItem(value: model, child: Text(model)),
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
                    child: Text(context.tr(effort)),
                  ),
              ],
              onChanged: director.busy
                  ? null
                  : (value) {
                      if (value != null) widget.studio.selectEffort(value);
                    },
            ),
          IconButton(
            tooltip: context.tr('Reconnect'),
            onPressed: director.busy || studio.connecting
                ? null
                : widget.studio.connect,
            icon: const Icon(Icons.refresh),
          ),
          if (widget.director.spending != null)
            DirectorSpendPanel(director: widget.director, state: director),
          if (director.busy || studio.message.isNotEmpty)
            Text(context.tr(director.busy ? director.stage : studio.message)),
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
              label: Text(context.tr('Discuss')),
            ),
            ButtonSegment(
              value: DirectorIntent.produce,
              label: Text(context.tr('Create and edit')),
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
          decoration: InputDecoration(labelText: context.tr('Edit scope')),
          items: [
            DropdownMenuItem(
              value: DirectorEditScope.request,
              child: Text(
                context.tr('Elements named or shown in your request'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            DropdownMenuItem(
              value: DirectorEditScope.selection,
              child: Text(context.tr('Selected elements only')),
            ),
            DropdownMenuItem(
              value: DirectorEditScope.scene,
              child: Text(context.tr('Current scene')),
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
            title: const LText('Video preview'),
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
                        return const LText(
                          'Describe your video, paste a script, or attach a recording. Discuss the direction and ask the director to create it. Changes can be undone in the editor.',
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
                              Text(
                                context.tr(
                                  m.role == 'user' ? 'You' : 'Video director',
                                ),
                                style: Theme.of(context).textTheme.labelLarge,
                              ),
                              const SizedBox(height: 6),
                              SelectableText(m.text),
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
                            title: Text(context.tr(state.recordingName)),
                            subtitle: LText(
                              state.projectAudio
                                  ? 'Project audio selected. Direct from audio backs up the original and rebuilds the range between chosen recordings, replacing silent drawings and cameras inside it. Regular creation keeps existing scene timing.'
                                  : 'Review the transcript before creating scenes.',
                            ),
                            trailing: IconButton(
                              tooltip: context.tr('Remove recording'),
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
                                  child: SelectableText(state.transcript),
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
                                  avatar: Image.memory(
                                    image.png,
                                    width: directorReferenceThumbnail,
                                    height: directorReferenceThumbnail,
                                    fit: BoxFit.contain,
                                  ),
                                  label: Text(
                                    '${context.tr(image.role == DirectorImageRole.target ? 'Target screenshot' : 'Style reference')}: ${image.name}',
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
                          const LText(
                            'New videos reuse Visual Reference Studio. Technical scenes keep code and labels editable; illustrated scenes use your visual reference. Attached audio controls scene timing.',
                          ),
                        if (state.busy) ...[
                          const LinearProgressIndicator(),
                          Text(context.tr(state.stage)),
                        ],
                        if (state.error.isNotEmpty || importError != null)
                          Text(
                            context.tr(importError ?? state.error),
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                        const SizedBox(height: 8),
                        TextField(
                          key: const ValueKey('director-input'),
                          controller: input,
                          enabled: state.loaded && !state.busy,
                          minLines: 2,
                          maxLines: 5,
                          maxLength: directorMaxInput,
                          decoration: InputDecoration(
                            border: const OutlineInputBorder(),
                            labelText: context.tr('Message or video script'),
                          ),
                        ),
                        Wrap(
                          spacing: 8,
                          children: [
                            PopupMenuButton<DirectorImageRole>(
                              key: const ValueKey('director-attach-image'),
                              enabled: !state.busy && state.loaded,
                              tooltip: context.tr('Attach image'),
                              onSelected: _attachImage,
                              itemBuilder: (_) => [
                                for (final role in DirectorImageRole.values)
                                  PopupMenuItem(
                                    value: role,
                                    child: LText(
                                      role == DirectorImageRole.target
                                          ? 'Attach target screenshot'
                                          : 'Attach style reference',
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
                                    const LText('Attach image'),
                                  ],
                                ),
                              ),
                            ),
                            OutlinedButton.icon(
                              key: const ValueKey('director-audio'),
                              onPressed:
                                  state.busy ||
                                      !state.loaded ||
                                      !state.speechReady
                                  ? null
                                  : _attach,
                              icon: const Icon(Icons.attach_file),
                              label: const LText('Attach recording'),
                            ),
                            if (widget.director.supportsProjectAudio)
                              OutlinedButton.icon(
                                key: const ValueKey('director-project-audio'),
                                onPressed:
                                    state.busy ||
                                        !state.loaded ||
                                        !state.speechReady
                                    ? null
                                    : _projectAudio,
                                icon: const Icon(Icons.audio_file_outlined),
                                label: const LText('Use project audio'),
                              ),
                            if (!state.speechReady)
                              OutlinedButton(
                                onPressed: state.busy
                                    ? null
                                    : widget.director.prepareSpeech,
                                child: const LText(
                                  'Download speech model (574 MB)',
                                ),
                              ),
                            BlocBuilder<StudioCubit, StudioState>(
                              bloc: widget.studio,
                              builder: (_, studio) => Tooltip(
                                message: context.tr(
                                  'Save an original backup, then rebuild narration timing and replace old drawings and cameras between the first and last chosen recordings. Keep outside scenes and source audio; locked or hidden drawings stay protected.',
                                ),
                                child: OutlinedButton.icon(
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
                                  label: const LText('Direct from audio'),
                                ),
                              ),
                            ),
                            BlocBuilder<StudioCubit, StudioState>(
                              bloc: widget.studio,
                              builder: (_, studio) => FilledButton.icon(
                                key: const ValueKey('director-send'),
                                onPressed:
                                    state.busy ||
                                        !state.loaded ||
                                        !studio.connection.signedIn ||
                                        studio.busy
                                    ? null
                                    : _send,
                                icon: const Icon(Icons.send),
                                label: const LText('Send'),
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
        ? const Center(child: CircularProgressIndicator())
        : SingleChildScrollView(
            child: ProjectPlanPreview(
              plan: prepared!,
              artworks: widget.editor.artworks,
              audio: widget.audio,
            ),
          ),
  );
}
