import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../editor/application/editor_cubit.dart';
import '../../../../core/document/domain/element_exit.dart';
import '../../../../core/document/domain/project.dart';
import '../../../../core/rendering/timeline.dart';
import '../../../../core/rendering/renderer.dart';
import '../../../../core/rendering/board_background_painter.dart';
import '../../../../l10n/app_strings.dart';
import '../../../design_system/presentation/fields/numeric_field.dart';
import 'element_exit_cubit.dart';

Future<void> showElementExitDialog(
  BuildContext context,
  EditorCubit editor,
  Set<String> ids,
) async {
  if (!editor.state.scene.graphics.any(
    (g) => ids.contains(g.id) && !g.locked,
  )) {
    return;
  }
  await showDialog<void>(
    context: context,
    builder: (_) => _ElementExitDialog(editor: editor, ids: ids),
  );
}

class _ElementExitDialog extends StatefulWidget {
  const _ElementExitDialog({required this.editor, required this.ids});
  final EditorCubit editor;
  final Set<String> ids;
  @override
  State<_ElementExitDialog> createState() => _ElementExitDialogState();
}

class _ElementExitDialogState extends State<_ElementExitDialog>
    with SingleTickerProviderStateMixin {
  late final draft = ElementExitCubit(widget.editor, widget.ids);
  late final playback = AnimationController(vsync: this);
  late final renderer = DoodleRenderer(widget.editor.artworks);
  bool stale = false;
  @override
  void dispose() {
    playback.dispose();
    draft.close();
    super.dispose();
  }

  void edit(VoidCallback intent) {
    playback.stop();
    intent();
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<ElementExitCubit, ElementExitDraftState>(
    bloc: draft,
    builder: (context, state) => AlertDialog(
      title: Text(context.tr('After drawing')),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DropdownButtonFormField<bool>(
                initialValue: state.enabled,
                decoration: InputDecoration(
                  labelText: context.tr('Element behavior'),
                ),
                items: [
                  DropdownMenuItem(
                    value: false,
                    child: Text(context.tr('Keep visible')),
                  ),
                  DropdownMenuItem(
                    value: true,
                    child: Text(context.tr('Disappear after drawing')),
                  ),
                ],
                onChanged: (v) {
                  if (v != null) edit(() => draft.update(enabled: v));
                },
              ),
              if (state.enabled) ...[
                const SizedBox(height: 12),
                NumericField(
                  label: 'Keep visible after drawing (s)',
                  value: state.hold,
                  validator: (v) => ElementExitSettings.validHoldText(v)
                      ? null
                      : context.tr('Enter a finite number.'),
                  onValidityChanged: (v) => draft.update(holdInputValid: v),
                  onChanged: (v) => edit(() => draft.update(hold: v)),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<ExitMotion>(
                  initialValue: state.motion,
                  decoration: InputDecoration(
                    labelText: context.tr('Exit animation'),
                  ),
                  items: [
                    for (final v in ExitMotion.values)
                      DropdownMenuItem(
                        value: v,
                        child: Text(
                          context.tr(switch (v) {
                            ExitMotion.fade => 'Fade out',
                            ExitMotion.shrink => 'Shrink out',
                            ExitMotion.slide => 'Slide out',
                          }),
                        ),
                      ),
                  ],
                  onChanged: (v) {
                    if (v != null) edit(() => draft.update(motion: v));
                  },
                ),
                const SizedBox(height: 12),
                if (state.motion == ExitMotion.slide)
                  DropdownButtonFormField<ExitDirection>(
                    initialValue: state.direction,
                    decoration: InputDecoration(
                      labelText: context.tr('Exit direction'),
                    ),
                    items: [
                      for (final v in ExitDirection.values)
                        DropdownMenuItem(
                          value: v,
                          child: Text(
                            context.tr(switch (v) {
                              ExitDirection.left => 'Left',
                              ExitDirection.right => 'Right',
                              ExitDirection.up => 'Up',
                              ExitDirection.down => 'Down',
                            }),
                          ),
                        ),
                    ],
                    onChanged: (v) {
                      if (v != null) edit(() => draft.update(direction: v));
                    },
                  ),
                if (state.motion == ExitMotion.slide)
                  const SizedBox(height: 12),
                NumericField(
                  label: 'Exit duration (s)',
                  value: state.duration,
                  validator: (v) => ElementExitSettings.validDurationText(v)
                      ? null
                      : context.tr('Enter a finite number.'),
                  onValidityChanged: (v) => draft.update(durationInputValid: v),
                  onChanged: (v) => edit(() => draft.update(duration: v)),
                ),
                Text(
                  context.tr(
                    'Exit starts after drawing completes and the chosen hold. Scene and audio timing stay unchanged.',
                  ),
                ),
                if (!state.valid)
                  Text(
                    context.tr(
                      'Hold must be 0–3600 seconds; exit duration must be 0–10 seconds.',
                    ),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
              ],
              if (draft.exceedsScene)
                Text(
                  context.tr(
                    'Exit exceeds the scene end. Increase scene hold or shorten this behavior to see the full exit.',
                  ),
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: state.valid && !state.preparing
                    ? () async {
                        playback.stop();
                        await draft.prepare();
                        if (!mounted) return;
                        final plan = draft.state.preview;
                        if (plan != null && plan.duration > 0) {
                          final cue = plan.graphics
                              .where((g) => draft.ids.contains(g.graphic.id))
                              .firstOrNull;
                          playback.value =
                              ((cue?.exit?.start ?? cue?.start ?? 0) /
                                      plan.duration)
                                  .clamp(0.0, 1.0);
                        }
                      }
                    : null,
                icon: const Icon(Icons.preview_outlined),
                label: Text(
                  context.tr(
                    state.preparing ? 'Preparing preview…' : 'Preview exit',
                  ),
                ),
              ),
              if (state.failed)
                Text(
                  context.tr(
                    'Preview could not be prepared. Retry or reopen this draft.',
                  ),
                ),
              if (state.preview case final plan?)
                AnimatedBuilder(
                  animation: playback,
                  builder: (context, _) {
                    final time = playback.value * plan.duration;
                    return Column(
                      children: [
                        AspectRatio(
                          aspectRatio:
                              draft.sourceProject.settings.size.aspectRatio,
                          child: RepaintBoundary(
                            child: CustomPaint(
                              painter: _ExitPreviewPainter(
                                renderer,
                                draft.sourceProject.settings,
                                plan,
                                time,
                              ),
                            ),
                          ),
                        ),
                        Slider(
                          value: playback.value,
                          onChanged: (v) {
                            playback.stop();
                            playback.value = v;
                          },
                        ),
                        Text(
                          context
                              .tr('Preview time {time}s')
                              .replaceAll('{time}', time.toStringAsFixed(2)),
                        ),
                        TextButton.icon(
                          icon: Icon(
                            playback.isAnimating
                                ? Icons.pause
                                : Icons.play_arrow,
                          ),
                          label: Text(
                            context.tr(playback.isAnimating ? 'Pause' : 'Play'),
                          ),
                          onPressed: plan.duration <= 0
                              ? null
                              : () {
                                  if (playback.isAnimating) {
                                    playback.stop();
                                    setState(() {});
                                    return;
                                  }
                                  final cues = plan.graphics.where(
                                    (g) => draft.ids.contains(g.graphic.id),
                                  );
                                  final first = cues.firstOrNull;
                                  if (first == null) return;
                                  var end = 0.0;
                                  for (final cue in cues) {
                                    if (cue.playbackEnd > end) {
                                      end = cue.playbackEnd;
                                    }
                                  }
                                  final target = ((end + .5) / plan.duration)
                                      .clamp(0.0, 1.0);
                                  if (playback.value >= target) {
                                    playback.value =
                                        ((first.exit?.start ?? first.start) /
                                                plan.duration)
                                            .clamp(0.0, 1.0);
                                  }
                                  playback.animateTo(
                                    target,
                                    duration: Duration(
                                      microseconds:
                                          ((target - playback.value) *
                                                  plan.duration *
                                                  Duration
                                                      .microsecondsPerSecond)
                                              .round(),
                                    ),
                                  );
                                },
                        ),
                      ],
                    );
                  },
                ),
              if (stale)
                Text(
                  context.tr(
                    'The scene changed. Reopen this draft before applying.',
                  ),
                ),
              Text(
                context.tr(
                  'Applies to selected unlocked elements. Cancel leaves the project unchanged.',
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.tr('Cancel')),
        ),
        FilledButton(
          onPressed: state.valid
              ? () {
                  if (draft.apply()) {
                    Navigator.pop(context);
                  } else {
                    setState(() => stale = true);
                  }
                }
              : null,
          child: Text(context.tr('Apply')),
        ),
      ],
    ),
  );
}

class _ExitPreviewPainter extends CustomPainter {
  _ExitPreviewPainter(this.renderer, this.settings, this.plan, this.time);
  final DoodleRenderer renderer;
  final ProjectSettings settings;
  final ScenePlan plan;
  final double time;
  @override
  void paint(Canvas canvas, Size size) {
    if (settings.isTransparent) {
      BoardBackgroundPainter.checkerboard(canvas, size);
    }
    canvas.save();
    canvas.scale(
      size.width / settings.size.width,
      size.height / settings.size.height,
    );
    renderer.paintScene(canvas, settings, plan, time, showHand: false);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ExitPreviewPainter old) =>
      old.plan != plan || old.time != time || old.settings != settings;
}
