import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/document/domain/project.dart';
import '../../../../core/media/audio_playback.dart';
import '../../domain/sync_input_selection.dart';
import '../../../../l10n/app_strings.dart';
import '../../../scene_audio/presentation/audio_editor/widgets/audio_trim_editor.dart';
import '../../../segment_preview/presentation/preview_range/widgets/project_plan_preview.dart';
import '../../application/scene_sync_cubit.dart';
import '../../domain/sync_document.dart';
import 'widgets/scene_sync_cue_card.dart';
import '../../../design_system/presentation/buttons/app_button.dart';
import '../../../design_system/presentation/buttons/app_icon_button.dart';
import '../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../design_system/presentation/feedback/app_progress_indicator.dart';
import '../../../design_system/presentation/fields/app_text_field.dart';
import '../../../design_system/presentation/typography/app_text.dart';

export '../../scene_sync_feature.dart' show showSceneSynchronization;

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
      Widget preview() => state.busy || state.preview == null
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (state.busy) const AppProgressIndicator(),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: AppText(
                      (state.busy
                          ? context.localizeMessage(state.stage)
                          : context
                                .l10n
                                .analyzeNarrationPrepareEditablePreview),
                    ),
                  ),
                  if (state.busy &&
                      state.stage == 'Downloading the local speech model')
                    AppLinearProgressIndicator(value: state.progress),
                ],
              ),
            )
          : LayoutBuilder(
              builder: (context, constraints) => Center(
                child: SizedBox(
                  width: math.min(
                    constraints.maxWidth,
                    math.max(
                          0,
                          constraints.maxHeight - kMinInteractiveDimension,
                        ) *
                        widget.cubit.source.settings.size.aspectRatio,
                  ),
                  child: RepaintBoundary(
                    child: ProjectPlanPreview(
                      key: ValueKey(state.preview),
                      plan: state.preview!,
                      artworks: widget.cubit.editor.artworks,
                      audio: widget.audio,
                      initialFraction: 0,
                    ),
                  ),
                ),
              ),
            );
      Widget controls() => ListView(
        children: [
          AppText.title(widget.cubit.sourceScene.name),
          const SizedBox(height: 8),
          AppText(
            context
                .l10n
                .narrationAnalyzedLocallySceneArtworkTextSentExistingScriptStudioConnectionSemantic,
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: AppButton.secondaryIcon(
                  onPressed: state.interactionsBlocked ? null : addAudio,
                  icon: const Icon(Icons.audio_file_outlined),
                  label: AppText(context.l10n.addNarration),
                ),
              ),
              const SizedBox(width: 8),
              AppIconButton(
                onPressed: state.interactionsBlocked ? null : readScript,
                tooltip: context.l10n.importScript,
                icon: const Icon(Icons.description_outlined),
              ),
            ],
          ),
          for (final clip in state.clips)
            ListTile(
              dense: true,
              title: AppText(clip.clip.name),
              subtitle: AppText(
                context.l10n.secondsAbbreviationValue(
                  clip.duration.toStringAsFixed(2),
                ),
              ),
              onTap: state.interactionsBlocked ? null : () => editAudio(clip),
              trailing: AppIconButton(
                tooltip: context.l10n.remove,
                onPressed: state.interactionsBlocked
                    ? null
                    : () => widget.cubit.removeAudio(clip.id),
                icon: const Icon(Icons.remove_circle_outline),
              ),
            ),
          AppTextField(
            controller: script,
            minLines: 3,
            maxLines: 6,
            maxLength: 16000,
            decoration: InputDecoration(
              labelText: context.l10n.narrationScriptOptional,
              helperText: context.l10n.recordingTimingAuthority,
            ),
            onChanged: (value) => widget.cubit.setInput(script: value),
          ),
          DropdownButtonFormField<String>(
            initialValue: state.language,
            decoration: InputDecoration(labelText: context.l10n.speechLanguage),
            items: [
              for (final value in ['auto', 'ar', 'en'])
                DropdownMenuItem(
                  value: value,
                  child: AppText(switch (value) {
                    'ar' => context.l10n.arabicLanguage,
                    'en' => context.l10n.englishLanguage,
                    _ => context.l10n.detectAutomatically,
                  }),
                ),
            ],
            onChanged: (v) {
              if (v != null) widget.cubit.setInput(language: v);
            },
          ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: state.semanticOrder,
            onChanged: state.interactionsBlocked
                ? null
                : (v) => widget.cubit.setPolicy(semanticOrder: v),
            title: AppText(context.l10n.allowReviewedSemanticDrawingOrder),
            subtitle: AppText(
              context
                  .l10n
                  .drawingOrderAlsoChangesLayerCompositingReviewOverlappingArtwork,
            ),
          ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: state.preserveExisting,
            onChanged: state.interactionsBlocked
                ? null
                : (v) => widget.cubit.setPolicy(preserveExisting: v),
            title: AppText(context.l10n.pinAllExistingElementTimings),
          ),
          if (!state.modelReady)
            AppButton.secondaryIcon(
              onPressed: state.interactionsBlocked
                  ? null
                  : widget.cubit.downloadModel,
              icon: const Icon(Icons.download),
              label: AppText(context.l10n.downloadLocalSpeechModel547Mb),
            ),
          AppButton.primaryIcon(
            onPressed: state.interactionsBlocked || !state.modelReady
                ? null
                : widget.cubit.analyze,
            icon: const Icon(Icons.auto_awesome),
            label: AppText(context.l10n.analyzeSynchronize),
          ),
          if (state.busy)
            AppButton.text(
              onPressed: widget.cubit.cancel,
              child: AppText(context.l10n.cancelAnalysis),
            ),
          if (transcript != null)
            AppText(
              context.l10n
                  .newPenAccentsExistingMarksRetainedHandAppearsDuringDrawingUsingProject(
                    '${state.schedule?.cues.where((c) => c.isEmphasis && c.emphasis != SyncEmphasis.none).length ?? 0}',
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
                name:
                    widget.cubit.sourceScene.graphics
                        .where((g) => g.id == cue.graphicId)
                        .firstOrNull
                        ?.name ??
                    '',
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
                            Expanded(flex: 3, child: Center(child: preview())),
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
                                  children: [preview(), controls()],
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
                          '${issue.blocking ? '⚠' : '•'} ${context.localizeMessage(issue.message)}${issue.cueId == null ? '' : ' · ${widget.cubit.sourceScene.graphics.where((g) => g.id == issue.cueId).firstOrNull?.name ?? issue.cueId}'}',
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
