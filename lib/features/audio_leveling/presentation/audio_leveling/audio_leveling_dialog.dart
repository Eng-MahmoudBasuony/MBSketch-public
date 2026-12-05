export '../../data/loudness_engine.dart' show supportsLoudnessLeveling;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../editor/application/editor_cubit.dart';
import '../../../../core/media/application/waveform_cubit.dart';
import '../../../scene_audio/presentation/audio_editor/audio_trim_cubit.dart';
import '../../../../core/document/domain/project.dart';
import '../../../../core/media/audio_playback.dart';
import '../../../../l10n/app_strings.dart';
import '../../../design_system/presentation/fields/numeric_field.dart';
import '../../application/audio_leveling_draft_cubit.dart';
import '../../application/narration_leveling_document.dart';
import '../../application/editor_narration_leveling_document.dart';
import '../../domain/audio_leveling.dart';
import '../../data/loudness_engine.dart';
import '../../../design_system/presentation/buttons/app_button.dart';
import '../../../design_system/presentation/buttons/app_icon_button.dart';
import '../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../design_system/presentation/feedback/app_progress_indicator.dart';
import '../../../design_system/presentation/typography/app_text.dart';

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
  bool reviewed = false;
  List<PreparedAudioLevel>? previous;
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
        builder: (_) => _NarrationAudition(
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
      if (!identical(previous, state.results)) {
        reviewed = false;
        previous = state.results;
      }
      final rows = {
        for (final result in state.results) result.entry.key: result,
      };
      final entries = widget.cubit.entries;
      final groups = <String, List<NarrationEntry>>{};
      for (final entry in entries) {
        (groups[entry.key.$1] ??= []).add(entry);
      }
      final colors = Theme.of(context).colorScheme;
      final nextStep = state.busy
          ? context.l10n.preparingAudioYouCanCancelWithoutChangingProject
          : state.error != null
          ? context.localizeMessage(state.error!)
          : state.selected.isEmpty
          ? context.l10n.selectAtLeastOneRecordingContinue
          : !state.inputValid
          ? context.l10n.chooseTargetBetween3010Lufs
          : !state.canApply
          ? context.l10n.measureSelectedRecordingsPreviewChanges
          : !reviewed
          ? context.l10n.listenComparisonThenConfirmReviewApply
          : context.l10n.readyApplyYouCanUndoAllChangesOneStep;
      final recordingWidgets = <Widget>[
        _StepHeading(
          number: 1,
          title: context.l10n.chooseRecordings,
          detail: context.l10n.selected(state.selected.length, entries.length),
        ),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          tristate: true,
          value: state.selected.isEmpty
              ? false
              : state.selected.length == entries.length
              ? true
              : null,
          title: AppText(context.l10n.selectAllNarrationClips),
          onChanged: entries.isEmpty || state.busy || widget.cubit.stale
              ? null
              : (_) => widget.cubit.selectAll(
                  state.selected.length != entries.length,
                ),
        ),
        if (entries.isEmpty) AppText(context.l10n.projectHasNoNarrationClips),
        for (final group in groups.values) ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: AppText(
              group.first.sceneName,
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
          for (final entry in group)
            _LoudnessRow(
              entry: entry,
              result: rows[entry.key],
              selected: state.selected.contains(entry.key),
              onSelected: state.busy || widget.cubit.stale
                  ? null
                  : (v) => widget.cubit.select(entry.key, v),
              onAudition: audition,
            ),
        ],
      ];
      final settingsWidgets = <Widget>[
        _StepHeading(
          number: 2,
          title: context.l10n.chooseListeningLevel,
          detail: 'Use a target level, or match a recording that already sounds right.',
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
        _StepHeading(
          number: 3,
          title: context.l10n.listenReview,
          detail: 'After measuring, compare the original and prepared audio in the recording list.',
        ),
        if (state.results.isNotEmpty) ...[
          const SizedBox(height: 8),
          AppText(
            context.l10n.preparedChangesKeptUnchanged(
              state.results.where((r) => r.changed).length,
              state.results.where((r) => !r.changed).length,
            ),
            style: Theme.of(context).textTheme.titleSmall,
          ),
        ],
        if (state.canApply)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: reviewed,
            onChanged: (v) => setState(() => reviewed = v ?? false),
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
              onPressed: reviewed && state.canApply
                  ? () {
                      if (widget.cubit.apply()) Navigator.pop(context);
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
                  return _LevelingScroll(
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
                                  child: _LevelingScroll(
                                    children: recordingWidgets,
                                  ),
                                ),
                                const SizedBox(width: 24),
                                Expanded(
                                  flex: 2,
                                  child: _LevelingScroll(
                                    trailing: configuration,
                                    children: const [],
                                  ),
                                ),
                              ],
                            );
                          }
                          return _LevelingScroll(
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

class _LevelingScroll extends StatefulWidget {
  const _LevelingScroll({required this.children, this.trailing});
  final List<Widget> children;
  // Configuration/footer must stay mounted even outside the viewport.
  final Widget? trailing;
  @override
  State<_LevelingScroll> createState() => _LevelingScrollState();
}

class _LevelingScrollState extends State<_LevelingScroll> {
  final controller = ScrollController();
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scrollbar(
    controller: controller,
    child: CustomScrollView(
      controller: controller,
      primary: false,
      slivers: [
        SliverList.list(children: widget.children),
        if (widget.trailing != null) SliverToBoxAdapter(child: widget.trailing),
      ],
    ),
  );
}

class _StepHeading extends StatelessWidget {
  const _StepHeading({
    required this.number,
    required this.title,
    required this.detail,
  });
  final int number;
  final String title, detail;
  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      CircleAvatar(
        radius: 14,
        backgroundColor: Theme.of(context).colorScheme.primaryContainer,
        foregroundColor: Theme.of(context).colorScheme.onPrimaryContainer,
        child: AppText.label('$number'),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppText.title(title),
            const SizedBox(height: 4),
            AppText(
              detail,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    ],
  );
}

class _LoudnessRow extends StatelessWidget {
  const _LoudnessRow({
    required this.entry,
    required this.result,
    required this.selected,
    required this.onSelected,
    required this.onAudition,
  });
  final NarrationEntry entry;
  final PreparedAudioLevel? result;
  final bool selected;
  final ValueChanged<bool>? onSelected;
  final Future<void> Function(NarrationEntry, AudioClip, String) onAudition;
  String measured(LoudnessMeasurement m) =>
      m.integrated?.toStringAsFixed(1) ?? '—';
  @override
  Widget build(BuildContext context) {
    final row = result;
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: selected ? colors.primary : colors.outlineVariant,
          ),
        ),
        color: selected
            ? colors.surfaceContainerHigh
            : colors.surfaceContainerLow,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: selected,
                title: AppText(entry.audio.clip.name),
                onChanged: onSelected == null
                    ? null
                    : (v) => onSelected!(v ?? false),
              ),
              if (row != null) ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      !row.atTarget
                          ? Icons.warning_amber_rounded
                          : row.changed
                          ? Icons.check_circle_outline
                          : Icons.check,
                      size: 20,
                      color: row.atTarget ? colors.primary : colors.error,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: AppText(
                        !row.before.audible
                            ? context.l10n.noMeasurableLoudnessRecordingRetained
                            : !row.atTarget
                            ? context.l10n.targetNotReachedSafely
                            : row.changed
                            ? context.l10n.leveledAudioPrepared
                            : context.l10n.alreadyAtTargetUnchanged,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: AppText.caption(
                    '${measured(row.before)} → ${measured(row.after)} LUFS',
                  ),
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    AppButton.textIcon(
                      onPressed: () => onAudition(
                        row.entry,
                        row.entry.audio.clip,
                        'Listen before',
                      ),
                      icon: const Icon(Icons.play_arrow),
                      label: AppText(context.l10n.listenBefore),
                    ),
                    AppButton.textIcon(
                      onPressed: () =>
                          onAudition(row.entry, row.output, 'Listen after'),
                      icon: const Icon(Icons.play_arrow),
                      label: AppText(context.l10n.listenAfter),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Reuses trim audition's shared playback and lifecycle without editing audio.
class _NarrationAudition extends StatefulWidget {
  const _NarrationAudition({required this.source, required this.label});
  final String label;
  final SceneAudioClip source;
  @override
  State<_NarrationAudition> createState() => _NarrationAuditionState();
}

class _NarrationAuditionState extends State<_NarrationAudition> {
  late final audio = AudioPlayback();
  late final cubit = AudioTrimCubit(widget.source, audio);
  @override
  void dispose() {
    cubit.close().whenComplete(audio.dispose);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<AudioTrimCubit, AudioTrimState>(
        bloc: cubit,
        builder: (context, state) => AppDialog.alert(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              AppText(context.localizeMessage(widget.label)),
              AppText.body(widget.source.clip.name),
            ],
          ),
          content: SizedBox(
            width: 600,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Slider(
                    min: state.start,
                    max: state.end,
                    value: state.position.clamp(state.start, state.end),
                    onChanged: state.busy ? null : cubit.seek,
                  ),
                ),
                AppIconButton(
                  tooltip: (state.playing
                      ? context.l10n.pause
                      : context.l10n.play),
                  onPressed: state.busy
                      ? null
                      : state.playing
                      ? cubit.pause
                      : cubit.play,
                  icon: Icon(state.playing ? Icons.pause : Icons.play_arrow),
                ),
                if (state.error != null)
                  AppText(context.localizeMessage(state.error!)),
              ],
            ),
          ),
          actions: [
            AppButton.text(
              onPressed: () => Navigator.pop(context),
              child: AppText(context.l10n.close),
            ),
          ],
        ),
      );
}
