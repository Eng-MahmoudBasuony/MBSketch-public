import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/document/domain/project.dart';
import '../../../../core/media/audio_playback.dart';
import '../../../../l10n/app_strings.dart';
import '../../../design_system/presentation/buttons/app_button.dart';
import '../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../design_system/presentation/typography/app_text.dart';
import '../../../scene_audio/presentation/audio_editor/widgets/audio_trim_editor.dart';
import '../../domain/sessions/scene_sync_cubit.dart';
import '../../domain/sync_document.dart';
import '../../domain/sync_input_selection.dart';
import 'widgets/scene_sync_cue_card.dart';
import 'widgets/scene_sync_inputs.dart';
import 'widgets/scene_sync_preview.dart';

/// Public view accepts borrowed dependencies for native and widget QA.
class SceneSyncDialog extends StatefulWidget {
  const SceneSyncDialog({
    super.key,
    required this.cubit,
    required this.audio,
    required this.inputs,
  });
  final SceneSyncCubit cubit;
  final AudioPlayback audio;
  final SyncInputSelection inputs;
  @override
  State<SceneSyncDialog> createState() => _SceneSyncDialogState();
}

class _SceneSyncDialogState extends State<SceneSyncDialog> {
  late final script = TextEditingController(text: widget.cubit.state.script);
  @override
  void initState() {
    super.initState();
    widget.cubit.initialize();
  }

  @override
  void dispose() {
    script.dispose();
    super.dispose();
  }

  Future<void> addAudio() => widget.cubit.importAudio(widget.inputs);

  Future<void> readScript() async {
    final text = await widget.cubit.importScript(widget.inputs);
    if (mounted && text != null) script.text = text;
  }

  Future<void> editAudio(SceneAudioClip clip) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AppDialog.alert(
        title: AppText(ctx.l10n.editAudio),
        content: SizedBox(
          width: 600,
          height: MediaQuery.sizeOf(ctx).height * .65,
          child: AudioTrimEditor(
            source: clip,
            waveforms: widget.cubit.waveforms,
            onSave: (value) {
              widget.cubit.editAudio(clip.id, value);
              Navigator.pop(ctx);
            },
            onCancel: () => Navigator.pop(ctx),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<SceneSyncCubit, SceneSyncState>(
    bloc: widget.cubit,
    builder: (context, state) {
      final colors = Theme.of(context).colorScheme;
      final error = state.displayError;
      final transcript = state.transcript;
      final cues = state.schedule?.cues ?? const <SyncCue>[];
      final names = <String, String>{
        if (cues.isNotEmpty || state.schedule?.issues.isNotEmpty == true)
          for (final graphic in widget.cubit.sourceScene.graphics.reversed)
            graphic.id: graphic.name,
      };
      final preview = SceneSyncPreview(
        state: state,
        aspectRatio: widget.cubit.source.settings.size.aspectRatio,
        artworks: widget.cubit.editor.artworks,
        audio: widget.audio,
      );
      Widget controls() => ListView(
        children: [
          ...sceneSyncInputs(
            context,
            state: state,
            cubit: widget.cubit,
            script: script,
            addAudio: addAudio,
            readScript: readScript,
            editAudio: editAudio,
          ),
          if (transcript != null)
            AppText(
              context.l10n
                  .newPenAccentsExistingMarksRetainedHandAppearsDuringDrawingUsingProject(
                    '${state.emphasisCount}',
                  ),
            ),
          if (transcript != null)
            ExpansionTile(
              title: AppText(context.l10n.recognizedSpeechTiming),
              children: [
                SizedBox(
                  height: 180,
                  child: ListView.builder(
                    itemCount: transcript.words.length,
                    itemBuilder: (ctx, i) {
                      final w = transcript.words[i];
                      return ListTile(
                        dense: true,
                        title: AppText('$i · ${w.text}'),
                        subtitle: AppText(
                          '${w.start.toStringAsFixed(2)}–${w.end.toStringAsFixed(2)} s · ${(w.confidence * 100).round()}%',
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          if (cues.isNotEmpty) ...[
            const Divider(),
            AppText(
              context
                  .l10n
                  .selectElementsResynchronizeOnlyPartEditedValuesPinnedAutomatically,
            ),
            Row(
              children: [
                Expanded(
                  child: AppButton.secondary(
                    onPressed: state.interactionsBlocked
                        ? null
                        : () => widget.cubit.resynchronize(),
                    child: AppText(context.l10n.resynchronizeScene),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: AppButton.secondary(
                    onPressed:
                        state.interactionsBlocked || state.selected.isEmpty
                        ? null
                        : () => widget.cubit.resynchronize(selectedOnly: true),
                    child: AppText(context.l10n.resynchronizeSelection),
                  ),
                ),
              ],
            ),
            for (final cue in cues)
              SceneSyncCueCard(
                key: ValueKey((transcript, cue.id)),
                cue: cue,
                name: names[cue.graphicId] ?? '',
                transcript: transcript!,
                selected: state.selected.contains(cue.graphicId),
                busy: state.interactionsBlocked,
                onSelect: (v) => widget.cubit.select(cue.graphicId, v),
                onEdit: widget.cubit.editCue,
                onFieldValidity: widget.cubit.setFieldValidity,
                onLink: (first, last) => widget.cubit.editWord(
                  cue.graphicId,
                  first: first,
                  last: last,
                ),
              ),
          ],
        ],
      );
      return AppDialog.alert(
        title: AppText(context.l10n.synchronizeSceneNarration),
        content: SizedBox(
          width: 1260,
          height: MediaQuery.sizeOf(context).height * .78,
          child: Column(
            children: [
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: AppText(
                    context.localizeMessage(error),
                    style: TextStyle(color: colors.error),
                  ),
                ),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) => constraints.maxWidth >= 900
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(flex: 3, child: Center(child: preview)),
                            const SizedBox(width: 16),
                            Expanded(flex: 2, child: controls()),
                          ],
                        )
                      : DefaultTabController(
                          length: 2,
                          child: Column(
                            children: [
                              TabBar(
                                tabs: [
                                  Tab(child: AppText(context.l10n.preview)),
                                  Tab(child: AppText(context.l10n.timing)),
                                ],
                              ),
                              Expanded(
                                child: TabBarView(
                                  children: [preview, controls()],
                                ),
                              ),
                            ],
                          ),
                        ),
                ),
              ),
              if (state.schedule?.issues.isNotEmpty == true)
                SizedBox(
                  height: 92,
                  child: ListView(
                    children: [
                      for (final issue in state.schedule!.issues)
                        AppText(
                          '${issue.blocking ? '⚠' : '•'} ${context.localizeMessage(issue.message)}${issue.cueId == null ? '' : ' · ${names[issue.cueId] ?? issue.cueId}'}',
                          style: TextStyle(
                            color: issue.blocking
                                ? colors.error
                                : colors.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: state.reviewed,
                onChanged: state.canApply
                    ? (value) => widget.cubit.setReviewed(value ?? false)
                    : null,
                title: AppText(
                  context.l10n.iReviewedNarrationTimingEmphasisPreview,
                ),
              ),
            ],
          ),
        ),
        actions: [
          AppButton.text(
            onPressed: () => Navigator.pop(context),
            child: AppText(context.l10n.cancel),
          ),
          AppButton.primary(
            onPressed: state.canApplyReviewed
                ? () {
                    if (widget.cubit.applyReviewed()) {
                      Navigator.pop(context);
                    }
                  }
                : null,
            child: AppText(context.l10n.apply),
          ),
        ],
      );
    },
  );
}
