import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/document/domain/project.dart';
import '../../../../core/rendering/renderer.dart';
import '../../../../core/rendering/timeline.dart';
import '../../../../l10n/app_strings.dart';
import '../../../design_system/presentation/widgets/timing_field.dart';
import '../../domain/focus_effect.dart';
import 'focus_draft_cubit.dart';
import 'widgets/focus_canvas.dart';
import '../../domain/focus_targets.dart';

class FocusDialog extends StatefulWidget {
  const FocusDialog({
    super.key,
    required this.scene,
    required this.settings,
    this.target,
    this.targetIds = const [],
    required this.defaultStart,
    this.original,
    this.scenePlan,
    this.renderer,
  });
  final Scene scene;
  final ProjectSettings settings;
  final Graphic? target;
  final List<String> targetIds;
  final double defaultStart;
  final FocusEffect? original;
  final ScenePlan? scenePlan;
  final DoodleRenderer? renderer;
  @override
  State<FocusDialog> createState() => _FocusDialogState();
}

class _FocusDialogState extends State<FocusDialog>
    with SingleTickerProviderStateMixin {
  final form = GlobalKey<FormState>();
  final clock = ValueNotifier<double>(0);
  late final animation = AnimationController(vsync: this)..addListener(onFrame);
  late final draft = FocusDraftCubit(
    widget.scene,
    widget.settings,
    widget.scenePlan,
    widget.original ??
        FocusEffect.selection(
          id: newId(),
          targetIds: widget.targetIds.isNotEmpty
              ? widget.targetIds
              : [widget.target!.id],
          start: widget.defaultStart,
        ),
  );
  late final paddingInput = TextEditingController(
    text: (draft.state.effect.padding * 100).toStringAsFixed(0),
  );
  final paddingFocus = FocusNode();
  bool moving = false;
  String? formError;
  void onFrame() => clock.value =
      draft.state.effect.start +
      animation.value * (draft.state.effect.end - draft.state.effect.start);
  void change(FocusEffect effect) {
    animation.stop();
    setState(() {
      moving = false;
      formError = null;
    });
    if (!paddingFocus.hasFocus) {
      paddingInput.text = (effect.padding * 100).toStringAsFixed(0);
    }
    draft.update(effect);
  }

  void play() {
    if (!form.currentState!.validate() || draft.state.error != null) return;
    if (animation.isAnimating) {
      animation.stop();
      return;
    }
    animation.duration = Duration(
      microseconds:
          ((draft.state.effect.end - draft.state.effect.start) * 1000000)
              .round(),
    );
    setState(() => moving = true);
    clock.value = draft.state.effect.start;
    animation.forward(from: 0);
  }

  @override
  void dispose() {
    paddingInput.dispose();
    paddingFocus.dispose();
    animation.dispose();
    clock.dispose();
    draft.close();
    super.dispose();
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<FocusDraftCubit, FocusDraftState>(
    bloc: draft,
    builder: (context, state) {
      final e = state.effect;
      final colors = Theme.of(context).colorScheme;
      final targets = FocusTargets(widget.scene, e.targetIds);
      final entry = state.moves.firstOrNull;
      final frame = entry == null
          ? null
          : Rect.fromCenter(
              center: Offset(entry.toX, entry.toY),
              width: widget.settings.size.width / entry.toZoom,
              height: widget.settings.size.height / entry.toZoom,
            );
      final controls = Form(
        key: form,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                targets.present.isEmpty
                    ? context.tr('Missing focus targets')
                    : targets.present.map((g) => g.name).join(' · '),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Text(
                context.tr('Saved camera effect'),
                style: TextStyle(color: colors.primary),
              ),
              if (targets.missingCount > 0)
                Text(
                  context.tr(
                    'Some focus targets are missing. Saved framing is preserved.',
                  ),
                ),
              if (targets.hiddenCount > 0)
                Text(
                  context.tr(
                    'Hidden targets are excluded when updating framing.',
                  ),
                ),
              const SizedBox(height: 8),
              Tooltip(
                message: context.tr(
                  targets.canRefresh ? 'Update framing from elements' : 'No visible focus targets remain. Saved motion can still play or be removed.',
                ),
                child: OutlinedButton.icon(
                  key: const ValueKey('focus-refresh-framing'),
                  onPressed: targets.canRefresh
                      ? () {
                          animation.stop();
                          setState(() {
                            moving = false;
                            formError = null;
                          });
                          draft.refreshFraming();
                        }
                      : null,
                  icon: const Icon(Icons.refresh),
                  label: Text(context.tr('Update framing from elements')),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                context.tr('Space around selection'),
                style: Theme.of(context).textTheme.titleSmall,
              ),
              Row(
                children: [
                  Expanded(
                    child: Slider(
                      key: const ValueKey('focus-padding'),
                      value: e.padding,
                      max: FocusLimits.maxPadding,
                      label: '${(e.padding * 100).round()}%',
                      onChangeStart: (_) => paddingFocus.unfocus(),
                      onChanged: (v) => change(e.copyWith(padding: v)),
                    ),
                  ),
                  SizedBox(
                    width: 76,
                    child: TextFormField(
                      controller: paddingInput,
                      focusNode: paddingFocus,
                      textDirection: TextDirection.ltr,
                      decoration: const InputDecoration(suffixText: '%'),
                      keyboardType: TextInputType.number,
                      validator: (s) {
                        final v = double.tryParse(s ?? '');
                        return v != null && v >= 0 && v <= 100
                            ? null
                            : context.tr('Enter a valid time.');
                      },
                      onChanged: (s) {
                        final v = double.tryParse(s);
                        if (v != null && v >= 0 && v <= 100) {
                          change(e.copyWith(padding: v / 100));
                        }
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TimingField(
                label: 'Start time (s)',
                value: e.start,
                onChanged: (v) => change(e.copyWith(start: v)),
              ),
              TimingField(
                label: 'Focus transition (s)',
                value: e.transition,
                min: FocusLimits.minTransition,
                max: FocusLimits.maxTransition,
                onChanged: (v) => change(e.copyWith(transition: v)),
              ),
              TimingField(
                label: 'Focus hold (s)',
                value: e.hold,
                max: FocusLimits.maxHold,
                onChanged: (v) => change(e.copyWith(hold: v)),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(context.tr('Return to starting camera')),
                value: e.returnToStart,
                onChanged: (v) => change(e.copyWith(returnToStart: v)),
              ),
              if (e.returnToStart)
                TimingField(
                  label: 'Return transition (s)',
                  value: e.returnTransition,
                  min: FocusLimits.minTransition,
                  max: FocusLimits.maxTransition,
                  onChanged: (v) => change(e.copyWith(returnDuration: v)),
                ),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colors.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(context.tr('Effect ends at')),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        '${e.end.toStringAsFixed(2)} ${context.tr('s')}',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (!e.returnToStart)
                Text(
                  context.tr(
                    'The camera stays focused until the scene ends. Later camera effects are not allowed.',
                  ),
                ),
              Text(
                context.tr(
                  'Framing is captured when applied. Moving elements, changing timing or ungrouping does not change it. Update framing explicitly to use current elements.',
                ),
                style: Theme.of(context).textTheme.bodySmall,
              ),
              if (widget.original != null)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(context.tr('Enable focus effect')),
                  subtitle: Text(
                    context.tr('Disable without removing settings'),
                  ),
                  value: e.enabled,
                  onChanged: (v) => change(e.copyWith(enabled: v)),
                ),
            ],
          ),
        ),
      );
      final preview = ColoredBox(
        color: colors.surfaceContainerLowest,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: LayoutBuilder(
            builder: (context, area) => Column(
              children: [
                if (area.maxHeight > 180)
                  Row(
                    children: [
                      const Icon(Icons.crop_free, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          context.tr(
                            moving
                                ? 'Motion preview · not saved'
                                : 'Video framing · editor guide',
                          ),
                        ),
                      ),
                    ],
                  ),
                if (area.maxHeight > 180) const SizedBox(height: 12),
                Expanded(
                  child: Center(
                    child: AspectRatio(
                      aspectRatio: widget.settings.size.aspectRatio,
                      child: RepaintBoundary(
                        child: widget.renderer != null && state.plan != null
                            ? CustomPaint(
                                key: const ValueKey('focus-canvas'),
                                painter: FocusCanvas(
                                  renderer: widget.renderer!,
                                  settings: widget.settings,
                                  plan: state.plan!,
                                  clock: clock,
                                  moving: moving,
                                  frame: frame,
                                  accent: colors.primary,
                                ),
                              )
                            : Center(
                                child: Text(
                                  context.tr('Adjust timing to see framing'),
                                ),
                              ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final roomy = constraints.maxWidth >= 420;
                    void showFrame() {
                      animation.stop();
                      setState(() => moving = false);
                    }

                    return Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Tooltip(
                          message: context.tr('Preview motion'),
                          child: roomy
                              ? FilledButton.icon(
                                  onPressed: state.error == null ? play : null,
                                  icon: const Icon(Icons.play_arrow),
                                  label: Text(context.tr('Preview motion')),
                                )
                              : IconButton.filledTonal(
                                  onPressed: state.error == null ? play : null,
                                  icon: const Icon(Icons.play_arrow),
                                ),
                        ),
                        const SizedBox(width: 8),
                        Tooltip(
                          message: context.tr('Show framing'),
                          child: roomy
                              ? OutlinedButton.icon(
                                  onPressed: showFrame,
                                  icon: const Icon(Icons.crop_free),
                                  label: Text(context.tr('Show framing')),
                                )
                              : IconButton(
                                  onPressed: showFrame,
                                  icon: const Icon(Icons.crop_free),
                                ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: ValueListenableBuilder<double>(
                            valueListenable: clock,
                            builder: (_, t, _) => Text(
                              '${(moving ? t : e.end).toStringAsFixed(2)} ${context.tr('s')}',
                              textDirection: TextDirection.ltr,
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      );
      return Dialog(
        insetPadding: const EdgeInsets.all(16),
        clipBehavior: Clip.antiAlias,
        child: SizedBox(
          width: 1160,
          height: 780,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 12, 12),
                child: Row(
                  children: [
                    const Icon(Icons.center_focus_strong),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        context.tr('Focus on selection'),
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    IconButton(
                      tooltip: context.tr('Cancel'),
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) => constraints.maxWidth >= 760
                      ? Row(
                          children: [
                            Expanded(child: preview),
                            const VerticalDivider(width: 1),
                            SizedBox(width: 360, child: controls),
                          ],
                        )
                      : Column(
                          children: [
                            SizedBox(
                              height: constraints.maxHeight * .35,
                              child: preview,
                            ),
                            const Divider(height: 1),
                            Expanded(child: controls),
                          ],
                        ),
                ),
              ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (state.error != null || formError != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          context.tr(state.error ?? formError!),
                          style: TextStyle(color: colors.error),
                        ),
                      ),
                    Row(
                      children: [
                        if (widget.original != null)
                          Tooltip(
                            message: context.tr('Remove focus effect'),
                            child: MediaQuery.sizeOf(context).width >= 800
                                ? TextButton.icon(
                                    onPressed: () =>
                                        Navigator.pop(context, <CameraMove>[]),
                                    icon: Icon(
                                      Icons.delete_outline,
                                      color: colors.error,
                                    ),
                                    label: Text(
                                      context.tr('Remove focus effect'),
                                      style: TextStyle(color: colors.error),
                                    ),
                                  )
                                : IconButton(
                                    icon: Icon(
                                      Icons.delete_outline,
                                      color: colors.error,
                                    ),
                                    onPressed: () =>
                                        Navigator.pop(context, <CameraMove>[]),
                                  ),
                          ),
                        const Spacer(),
                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: Text(context.tr('Cancel')),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          onPressed: () {
                            if (!form.currentState!.validate()) {
                              setState(
                                () => formError = 'Check highlighted settings.',
                              );
                              return;
                            }
                            if (draft.state.error != null) {
                              setState(() => formError = draft.state.error);
                              return;
                            }
                            Navigator.pop(context, draft.state.moves);
                          },
                          child: Text(context.tr('Apply')),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
