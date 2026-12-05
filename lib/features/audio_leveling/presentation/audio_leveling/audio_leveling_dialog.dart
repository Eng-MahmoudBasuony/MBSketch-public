export '../../data/loudness_engine.dart' show supportsLoudnessLeveling;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../editor/application/editor_cubit.dart';
import '../../../../core/media/application/waveform_cubit.dart';
import '../../../../core/document/domain/project.dart';
import '../../../../l10n/app_strings.dart';
import '../../../design_system/presentation/fields/numeric_field.dart';
import '../../application/audio_leveling_draft_cubit.dart';
import '../../application/narration_leveling_document.dart';
import '../../application/editor_narration_leveling_document.dart';
import '../../domain/audio_leveling.dart';
import '../../data/loudness_engine.dart';
import '../../../design_system/presentation/buttons/app_button.dart';
import '../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../design_system/presentation/feedback/app_progress_indicator.dart';
import '../../../design_system/presentation/typography/app_text.dart';
import 'widgets/audio_leveling_instruction.dart';
import 'widgets/leveling_scroll.dart';
import 'widgets/leveling_step_heading.dart';
import 'widgets/loudness_row.dart';
import 'widgets/narration_audition_dialog.dart';

Future<void> showAudioLeveling(
  BuildContext context, {
  required EditorCubit editor,
  required WaveformRepository waveforms,
}) => showNarrationLeveling(
  context,
  document: EditorNarrationLevelingDocument(editor),
  waveforms: waveforms,
);

Future<void> showNarrationLeveling(
  BuildContext context, {
  required NarrationLevelingDocument document,
  required WaveformRepository waveforms,
  String description =
      'Keep narration at a consistent listening level across scenes.',
}) async {
  final engine = LocalLoudnessEngine();
  final cubit = AudioLevelingDraftCubit(document, waveforms, engine);
  try {
    await showDialog<void>(
      context: context,
      builder: (_) =>
          AudioLevelingDialog(cubit: cubit, description: description),
    );
  } finally {
    await cubit.close();
    await engine.close();
  }
}

class AudioLevelingDialog extends StatefulWidget {
  const AudioLevelingDialog({
    super.key,
    required this.cubit,
    this.description =
        'Keep narration at a consistent listening level across scenes.',
  });
  final AudioLevelingDraftCubit cubit;
  final String description;
  @override
  State<AudioLevelingDialog> createState() => _AudioLevelingDialogState();
}

enum _LevelingLayout { fullScroll, stacked, twoPane }

class _AudioLevelingDialogState extends State<AudioLevelingDialog> {
  static const _twoPaneWidth = 720.0;
  static const _compactHeight = 520.0;
  // Reparent the small configuration subtree during responsive layout changes.
  // Its fields retain their editing buffers and focus; recording rows stay lazy.
  final configurationKey = GlobalKey();
  _LevelingLayout? lastLayout;
  void trackLayout(_LevelingLayout next) {
    final changed = lastLayout != null && lastLayout != next;
    lastLayout = next;
    if (!changed) return;
    final focus = FocusManager.instance.primaryFocus;
    var insideConfiguration = false;
    focus?.context?.visitAncestorElements((element) {
      if (identical(element, configurationKey.currentContext)) {
        insideConfiguration = true;
        return false;
      }
      return true;
    });
    if (!insideConfiguration) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && focus!.hasFocus && focus.context != null) {
        Scrollable.ensureVisible(focus.context!, alignment: .5);
      }
    });
  }

  Future<void> audition(NarrationEntry entry, AudioClip clip, String label) =>
      showDialog<void>(
        context: context,
        builder: (_) => NarrationAuditionDialog(
          source: entry.audio.copyWith(clip: clip),
          label: label,
        ),
      );
  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<AudioLevelingDraftCubit, AudioLevelingState>(
    bloc: widget.cubit,
    builder: (context, state) {
      final entries = widget.cubit.entries;
      final groups = widget.cubit.groups;
      final colors = Theme.of(context).colorScheme;
      final nextStep = audioLevelingInstruction(context, state);
      final recordingWidgets = <Widget>[
        LevelingStepHeading(
          number: 1,
          title: context.l10n.chooseRecordings,
          detail: context.l10n.selected(state.selected.length, entries.length),
        ),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          tristate: true,
          value: widget.cubit.allSelected,
          title: AppText(context.l10n.selectAllNarrationClips),
          onChanged: entries.isEmpty || state.busy || widget.cubit.stale
              ? null
              : (_) => widget.cubit.selectAll(
                  state.selected.length != entries.length,
                ),
        ),
        if (entries.isEmpty) AppText(context.l10n.projectHasNoNarrationClips),
        for (final group in groups) ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: AppText(
              group.sceneName,
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
          for (final entry in group.entries)
            LoudnessRow(
              entry: entry,
              result: state.resultsByKey[entry.key],
              selected: state.selected.contains(entry.key),
              onSelected: state.busy || widget.cubit.stale
                  ? null
                  : (v) => widget.cubit.select(entry.key, v),
              onAudition: audition,
            ),
        ],
      ];
      final settingsWidgets = <Widget>[
        LevelingStepHeading(
          number: 2,
          title: context.l10n.chooseListeningLevel,
          detail: context.l10n.useTargetLevelMatchRecordingAlreadySoundsRight,
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<AudioLevelKey?>(
          initialValue: state.reference,
          isExpanded: true,
          decoration: InputDecoration(
            border: const OutlineInputBorder(),
            labelText: context.l10n.matchNarration,
          ),
          items: [
            DropdownMenuItem(
              value: null,
              child: AppText(context.l10n.setTargetLevel),
            ),
            for (final entry in entries)
              DropdownMenuItem(
                value: entry.key,
                child: AppText(
                  '${entry.sceneName} · ${entry.audio.clip.name}',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: state.busy || widget.cubit.stale
              ? null
              : widget.cubit.reference,
        ),
        const SizedBox(height: 8),
        if (state.reference == null) ...[
          NumericField(
            enabled: !state.busy && !widget.cubit.stale,
            label: context.l10n.targetLoudnessLufs,
            value: state.target,
            onChanged: widget.cubit.target,
            onValidityChanged: widget.cubit.validity,
            validator: (text) =>
                validNarrationTarget(double.tryParse(text ?? '') ?? double.nan)
                ? null
                : context.l10n.chooseTargetBetween3010Lufs,
          ),
          AppText(
            context
                .l10n
                .lufsMeasuresListeningLoudnessMoreNegativeValuesQuieter16StartingTarget,
          ),
        ] else
          AppText(
            context.l10n.referenceRecordingSetsLevelItOnlyChangedIfSelected,
          ),
        const SizedBox(height: 20),
        LevelingStepHeading(
          number: 3,
          title: context.l10n.listenReview,
          detail: 'After measuring, compare the original and prepared audio in the recording list.',
        ),
        if (state.results.isNotEmpty) ...[
          const SizedBox(height: 8),
          AppText(
            context.l10n.preparedChangesKeptUnchanged(
              state.changedCount,
              state.unchangedCount,
            ),
            style: Theme.of(context).textTheme.titleSmall,
          ),
        ],
        if (state.canApply)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: state.reviewed,
            onChanged: (value) => widget.cubit.review(value ?? false),
            title: AppText(context.l10n.iReviewedSelectedAudioLevels),
          ),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: AppText(context.l10n.whatChangesWhatStays),
          children: [
            Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppText(
                    context
                        .l10n
                        .onlySelectedNarrationLeveledMusicPencilAudioTimingTrimsPreserved,
                  ),
                  SizedBox(height: 8),
                  AppText(
                    context
                        .l10n
                        .originalRecordingsPreservedLosslessPreparedAudioIncreasesProjectSizeClipsWithin0,
                  ),
                ],
              ),
            ),
          ],
        ),
      ];
      final configuration = Column(
        key: configurationKey,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: settingsWidgets,
      );
      final headerWidgets = <Widget>[
        AppText(
          context.l10n.unifyNarrationLoudness,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 8),
        AppText(context.localizeMessage(widget.description)),
        const SizedBox(height: 16),
      ];
      final footerWidgets = <Widget>[
        const Divider(height: 24),
        if (state.busy) ...[
          AppLinearProgressIndicator(
            value: state.progress == 0 ? null : state.progress,
          ),
          const SizedBox(height: 8),
        ],
        Semantics(
          liveRegion: true,
          child: AppText(
            nextStep,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: state.error != null
                  ? colors.error
                  : colors.onSurfaceVariant,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          alignment: WrapAlignment.end,
          spacing: 8,
          runSpacing: 8,
          children: [
            AppButton.text(
              onPressed: () => Navigator.pop(context),
              child: AppText(context.l10n.cancel),
            ),
            if (state.busy)
              AppButton.secondary(
                onPressed: widget.cubit.cancel,
                child: AppText(context.l10n.cancelAnalysis),
              )
            else
              AppButton.primaryIcon(
                style: state.canApply
                    ? FilledButton.styleFrom(
                        backgroundColor: colors.secondaryContainer,
                        foregroundColor: colors.onSecondaryContainer,
                      )
                    : null,
                onPressed:
                    state.selected.isEmpty ||
                        !state.inputValid ||
                        widget.cubit.stale
                    ? null
                    : widget.cubit.analyze,
                icon: const Icon(Icons.equalizer),
                label: AppText(context.l10n.measurePrepareLoudness),
              ),
            AppButton.primary(
              onPressed: state.readyToApply
                  ? () {
                      if (widget.cubit.applyReviewed()) Navigator.pop(context);
                    }
                  : null,
              child: AppText(context.l10n.apply),
            ),
          ],
        ),
      ];
      return AppDialog.surface(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960, maxHeight: 720),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final scaledText =
                    MediaQuery.textScalerOf(context).scale(16) / 16;
                final fullScroll =
                    constraints.maxHeight < _compactHeight * scaledText;
                final twoPane = constraints.maxWidth >= _twoPaneWidth;
                trackLayout(
                  fullScroll
                      ? _LevelingLayout.fullScroll
                      : twoPane
                      ? _LevelingLayout.twoPane
                      : _LevelingLayout.stacked,
                );
                if (fullScroll) {
                  return LevelingScroll(
                    trailing: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 20),
                          child: configuration,
                        ),
                        ...footerWidgets,
                      ],
                    ),
                    children: [...headerWidgets, ...recordingWidgets],
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ...headerWidgets,
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          // Two readable panes on desktop; one scroll flow at compact widths.
                          if (twoPane) {
                            return Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Expanded(
                                  flex: 3,
                                  child: LevelingScroll(
                                    children: recordingWidgets,
                                  ),
                                ),
                                const SizedBox(width: 24),
                                Expanded(
                                  flex: 2,
                                  child: LevelingScroll(
                                    trailing: configuration,
                                    children: const [],
                                  ),
                                ),
                              ],
                            );
                          }
                          return LevelingScroll(
                            trailing: Padding(
                              padding: const EdgeInsets.only(top: 20),
                              child: configuration,
                            ),
                            children: recordingWidgets,
                          );
                        },
                      ),
                    ),
                    ...footerWidgets,
                  ],
                );
              },
            ),
          ),
        ),
      );
    },
  );
}
