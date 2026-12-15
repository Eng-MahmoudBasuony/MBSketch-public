import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/document/domain/project.dart';
import '../../../../core/rendering/renderer.dart';
import '../../../../core/rendering/timeline.dart';
import '../../../../l10n/app_strings.dart';
import '../../domain/focus_effect.dart';
import 'focus_draft_cubit.dart';
import 'widgets/focus_controls.dart';
import 'widgets/focus_preview.dart';
import '../../domain/focus_targets.dart';
import '../../../design_system/presentation/buttons/app_button.dart';
import '../../../design_system/presentation/buttons/app_icon_button.dart';
import '../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../design_system/presentation/typography/app_text.dart';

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
  bool invalidFields = false;
  void onFrame() => clock.value =
      draft.state.effect.start +
      animation.value * (draft.state.effect.end - draft.state.effect.start);
  void resetPreview() {
    animation.stop();
    setState(() {
      moving = false;
      invalidFields = false;
    });
  }

  void refreshFraming() {
    resetPreview();
    draft.refreshFraming();
  }

  void showFrame() {
    animation.stop();
    setState(() => moving = false);
  }

  void change(FocusEffect effect) {
    resetPreview();
    if (!paddingFocus.hasFocus) {
      paddingInput.text = (effect.padding * 100).toStringAsFixed(0);
    }
    draft.update(effect);
  }

  void apply() {
    if (!form.currentState!.validate()) {
      setState(() => invalidFields = true);
      return;
    }
    if (draft.state.error != null) return;
    Navigator.pop(context, draft.state.moves);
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
      final controls = FocusControls(
        formKey: form,
        effect: e,
        targets: FocusTargets(widget.scene, e.targetIds),
        editing: widget.original != null,
        paddingInput: paddingInput,
        paddingFocus: paddingFocus,
        onRefresh: refreshFraming,
        onChanged: change,
      );
      final preview = FocusPreview(
        state: state,
        settings: widget.settings,
        renderer: widget.renderer,
        clock: clock,
        moving: moving,
        onPlay: state.error == null ? play : null,
        onShowFrame: showFrame,
      );
      return AppDialog.surface(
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
                      child: AppText(
                        context.l10n.focusOnSelection,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    AppIconButton(
                      tooltip: context.l10n.cancel,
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
                    if (state.error != null || invalidFields)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: AppText(
                          state.error == null
                              ? context.l10n.checkHighlightedSettings
                              : context.localizeMessage(state.error!),
                          style: TextStyle(color: colors.error),
                        ),
                      ),
                    Row(
                      children: [
                        if (widget.original != null)
                          Tooltip(
                            message: context.l10n.removeFocusEffect,
                            child: MediaQuery.sizeOf(context).width >= 800
                                ? AppButton.textIcon(
                                    onPressed: () =>
                                        Navigator.pop(context, <CameraMove>[]),
                                    icon: Icon(
                                      Icons.delete_outline,
                                      color: colors.error,
                                    ),
                                    label: AppText(
                                      context.l10n.removeFocusEffect,
                                      style: TextStyle(color: colors.error),
                                    ),
                                  )
                                : AppIconButton(
                                    icon: Icon(
                                      Icons.delete_outline,
                                      color: colors.error,
                                    ),
                                    onPressed: () =>
                                        Navigator.pop(context, <CameraMove>[]),
                                  ),
                          ),
                        const Spacer(),
                        AppButton.text(
                          onPressed: () => Navigator.pop(context),
                          child: AppText(context.l10n.cancel),
                        ),
                        const SizedBox(width: 8),
                        AppButton.primary(
                          onPressed: apply,
                          child: AppText(context.l10n.apply),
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
