import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/document/domain/project.dart';
import '../../../../l10n/app_strings.dart';
import '../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../design_system/presentation/typography/app_text.dart';
import '../../domain/audio_leveling.dart';
import 'audio_leveling_draft_cubit.dart';
import 'widgets/leveling_actions.dart';
import 'widgets/leveling_configuration.dart';
import 'widgets/leveling_scroll.dart';
import 'widgets/leveling_step_heading.dart';
import 'widgets/loudness_row.dart';
import 'widgets/narration_audition_dialog.dart';

class AudioLevelingDialog extends StatefulWidget {
  const AudioLevelingDialog({super.key, required this.cubit, this.description});
  final AudioLevelingDraftCubit cubit;
  final String? description;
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
      final configuration = LevelingConfiguration(
        key: configurationKey,
        state: state,
        cubit: widget.cubit,
      );
      final headerWidgets = <Widget>[
        AppText(
          context.l10n.unifyNarrationLoudness,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 8),
        AppText(switch (widget.description) {
          final description? => context.localizeMessage(description),
          null =>
            context.l10n.keepNarrationAtConsistentListeningLevelAcrossScenes,
        }),
        const SizedBox(height: 16),
      ];
      final actions = LevelingActions(state: state, cubit: widget.cubit);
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
                        actions,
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
                    actions,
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
