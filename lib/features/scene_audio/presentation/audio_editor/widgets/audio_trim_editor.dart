import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../audio_trim_cubit.dart';
import '../../../../../core/media/application/waveform_cubit.dart';
import '../../../../../core/document/domain/project.dart';
import '../../../../../core/rendering/audio_timeline.dart';
import '../../../../../core/media/audio_playback.dart';
import '../../../../../l10n/app_strings.dart';
import 'audio_waveform.dart';
import '../../../../design_system/presentation/fields/numeric_field.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/feedback/app_progress_indicator.dart';
import '../../../../design_system/presentation/typography/app_text.dart';

class AudioTrimEditor extends StatefulWidget {
  const AudioTrimEditor({
    super.key,
    required this.source,
    required this.waveforms,
    required this.onSave,
    required this.onCancel,
    this.createPlayback,
  });
  final SceneAudioClip source;
  final WaveformRepository waveforms;
  final ValueChanged<AudioClip> onSave;
  final VoidCallback onCancel;
  final AudioPlayback Function()? createPlayback;
  @override
  State<AudioTrimEditor> createState() => _AudioTrimEditorState();
}

class _AudioTrimEditorState extends State<AudioTrimEditor> {
  // This view is the explicit composition/ownership boundary for audition.
  late final playback = widget.createPlayback?.call() ?? AudioPlayback();
  late final cubit = AudioTrimCubit(widget.source, playback);
  @override
  void dispose() {
    cubit.close().whenComplete(playback.dispose);
    super.dispose();
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<AudioTrimCubit, AudioTrimState>(
    bloc: cubit,
    builder: (context, state) {
      final duration = cubit.duration;
      final colors = Theme.of(context).colorScheme;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppText.title(widget.source.clip.name),
                  const SizedBox(height: 12),
                  AppText(
                    context
                        .l10n
                        .dragTrimHandlesKeepRangeMovePlayheadAuditionAnyPoint,
                  ),
                  const SizedBox(height: 16),
                  // Time always runs left-to-right, including Arabic interfaces.
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Column(
                      children: [
                        SizedBox(
                          height: 96,
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              final left = (state.start / duration).clamp(
                                0.0,
                                1.0,
                              );
                              final right = (state.end / duration).clamp(
                                left,
                                1.0,
                              );
                              return Stack(
                                fit: StackFit.expand,
                                children: [
                                  DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: colors.surfaceContainerHigh,
                                    ),
                                  ),
                                  RepaintBoundary(
                                    child: AudioWaveform(
                                      region: AudioRegion(
                                        AudioClip(
                                          name: widget.source.clip.name,
                                          data: widget.source.clip.data,
                                          beforeLeveling:
                                              widget.source.clip.beforeLeveling,
                                        ),
                                        start: 0,
                                        duration: duration,
                                      ),
                                      repository: widget.waveforms,
                                    ),
                                  ),
                                  Positioned(
                                    left: 0,
                                    top: 0,
                                    bottom: 0,
                                    width: left * constraints.maxWidth,
                                    child: ColoredBox(
                                      color: colors.scrim.withValues(
                                        alpha: .45,
                                      ),
                                    ),
                                  ),
                                  Positioned(
                                    right: 0,
                                    top: 0,
                                    bottom: 0,
                                    width: (1 - right) * constraints.maxWidth,
                                    child: ColoredBox(
                                      color: colors.scrim.withValues(
                                        alpha: .45,
                                      ),
                                    ),
                                  ),
                                  Positioned(
                                    left:
                                        (state.position / duration).clamp(
                                          0.0,
                                          1.0,
                                        ) *
                                        (constraints.maxWidth - 2),
                                    top: 0,
                                    bottom: 0,
                                    width: 2,
                                    child: ColoredBox(color: colors.tertiary),
                                  ),
                                  Positioned.fill(
                                    child: Semantics(
                                      label: context.l10n.audioPlayhead,
                                      child: GestureDetector(
                                        behavior: HitTestBehavior.opaque,
                                        onTapUp: state.busy
                                            ? null
                                            : (d) => cubit.seek(
                                                d.localPosition.dx /
                                                    constraints.maxWidth *
                                                    duration,
                                              ),
                                        onHorizontalDragStart: state.busy
                                            ? null
                                            : (d) {
                                                cubit.beginScrub();
                                                cubit.scrub(
                                                  d.localPosition.dx /
                                                      constraints.maxWidth *
                                                      duration,
                                                );
                                              },
                                        onHorizontalDragUpdate: state.busy
                                            ? null
                                            : (d) => cubit.scrub(
                                                d.localPosition.dx /
                                                    constraints.maxWidth *
                                                    duration,
                                              ),
                                        onHorizontalDragEnd: state.busy
                                            ? null
                                            : (_) => cubit.endScrub(
                                                cubit.state.position,
                                              ),
                                        onHorizontalDragCancel: state.busy
                                            ? null
                                            : cubit.pause,
                                      ),
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                        RangeSlider(
                          min: 0,
                          max: duration,
                          values: RangeValues(
                            state.start.clamp(0, duration),
                            state.end.clamp(
                              state.start.clamp(0, duration),
                              duration,
                            ),
                          ),
                          labels: RangeLabels(
                            state.start.toStringAsFixed(2),
                            state.end.toStringAsFixed(2),
                          ),
                          semanticFormatterCallback: (v) =>
                              context.l10n.seconds(v.toStringAsFixed(2)),
                          onChanged: state.busy
                              ? null
                              : (v) => cubit.bounds(v.start, v.end),
                        ),
                        Slider(
                          min: 0,
                          max: duration,
                          value: state.position.clamp(0, duration),
                          secondaryTrackValue: duration,
                          activeColor: colors.tertiary,
                          semanticFormatterCallback: (v) =>
                              context.l10n.playheadS(v.toStringAsFixed(2)),
                          onChangeStart: state.busy
                              ? null
                              : (_) => cubit.beginScrub(),
                          onChanged: state.busy ? null : cubit.scrub,
                          onChangeEnd: state.busy ? null : cubit.endScrub,
                        ),
                      ],
                    ),
                  ),
                  AppText(
                    context.l10n.playheadS(state.position.toStringAsFixed(2)),
                  ),
                  AppText(
                    context.l10n.keptDurationS(
                      (state.end - state.start).toStringAsFixed(2),
                    ),
                  ),
                  const SizedBox(height: 12),
                  NumericField(
                    label: context.l10n.trimStartSeconds,
                    value: state.start,
                    onChanged: (v) => cubit.bounds(v, state.end),
                  ),
                  const SizedBox(height: 8),
                  NumericField(
                    label: context.l10n.trimEndSeconds,
                    value: state.end,
                    onChanged: (v) => cubit.bounds(state.start, v),
                  ),
                  if (!cubit.valid)
                    AppText(context.l10n.audioTrimEndMustFollowStart),
                  if (state.error != null)
                    AppText(context.localizeMessage(state.error!)),
                  if (state.busy) const AppLinearProgressIndicator(),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      AppButton.tonalIcon(
                        onPressed: state.busy || !cubit.valid
                            ? null
                            : () =>
                                  state.playing ? cubit.pause() : cubit.play(),
                        icon: Icon(
                          state.playing ? Icons.pause : Icons.play_arrow,
                        ),
                        label: AppText(
                          state.playing
                              ? context.l10n.pause
                              : context.l10n.previewSelection,
                        ),
                      ),
                      AppButton.textIcon(
                        onPressed: state.busy
                            ? null
                            : () => cubit.play(original: true),
                        icon: const Icon(Icons.hearing),
                        label: AppText(context.l10n.previewOriginalAudio),
                      ),
                      AppButton.text(
                        onPressed: state.busy
                            ? null
                            : () => cubit.bounds(0, duration),
                        child: AppText(context.l10n.resetTrim),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ),
          OverflowBar(
            alignment: MainAxisAlignment.end,
            spacing: 8,
            children: [
              AppButton.text(
                onPressed: widget.onCancel,
                child: AppText(context.l10n.cancel),
              ),
              AppButton.primary(
                onPressed: state.busy || !cubit.valid
                    ? null
                    : () => widget.onSave(cubit.trimmed),
                child: AppText(context.l10n.saveTrim),
              ),
            ],
          ),
        ],
      );
    },
  );
}
