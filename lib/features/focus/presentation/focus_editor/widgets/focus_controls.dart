import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/fields/app_text_field.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import '../../../../design_system/presentation/widgets/timing_field.dart';
import '../../../domain/focus_effect.dart';
import '../../../domain/focus_targets.dart';

class FocusControls extends StatelessWidget {
  const FocusControls({
    super.key,
    required this.formKey,
    required this.effect,
    required this.targets,
    required this.editing,
    required this.paddingInput,
    required this.paddingFocus,
    required this.onRefresh,
    required this.onChanged,
  });
  final GlobalKey<FormState> formKey;
  final FocusEffect effect;
  final FocusTargets targets;
  final bool editing;
  final TextEditingController paddingInput;
  final FocusNode paddingFocus;
  final VoidCallback onRefresh;
  final ValueChanged<FocusEffect> onChanged;

  double? _padding(String? input) {
    final percent = double.tryParse(input ?? '');
    if (percent == null ||
        !percent.isFinite ||
        percent < 0 ||
        percent > FocusLimits.maxPadding * 100) {
      return null;
    }
    return percent / 100;
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final e = effect;
    return Form(
      key: formKey,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppText.title(
              targets.present.isEmpty
                  ? context.l10n.missingFocusTargets
                  : targets.present.map((g) => g.name).join(' · '),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 8),
            AppText(
              context.l10n.savedCameraEffect,
              style: TextStyle(color: colors.primary),
            ),
            if (targets.missingCount > 0)
              AppText(
                context.l10n.someFocusTargetsMissingSavedFramingPreserved,
              ),
            if (targets.hiddenCount > 0)
              AppText(context.l10n.hiddenTargetsExcludedWhenUpdatingFraming),
            const SizedBox(height: 8),
            Tooltip(
              message: (targets.canRefresh
                  ? context.l10n.updateFramingElements
                  : context
                        .l10n
                        .noVisibleFocusTargetsRemainSavedMotionCanStillPlayRemoved),
              child: AppButton.secondaryIcon(
                key: const ValueKey('focus-refresh-framing'),
                onPressed: targets.canRefresh ? onRefresh : null,
                icon: const Icon(Icons.refresh),
                label: AppText(context.l10n.updateFramingElements),
              ),
            ),
            const SizedBox(height: 20),
            AppText(
              context.l10n.spaceAroundSelection,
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
                    onChanged: (v) => onChanged(e.copyWith(padding: v)),
                  ),
                ),
                SizedBox(
                  width: 76,
                  child: AppTextField.form(
                    controller: paddingInput,
                    focusNode: paddingFocus,
                    textDirection: TextDirection.ltr,
                    decoration: const InputDecoration(suffixText: '%'),
                    keyboardType: TextInputType.number,
                    validator: (s) {
                      return _padding(s) != null
                          ? null
                          : context.l10n.enterValidTime;
                    },
                    onChanged: (s) {
                      final v = _padding(s);
                      if (v != null) {
                        onChanged(e.copyWith(padding: v));
                      }
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TimingField(
              label: context.l10n.startTimeS,
              value: e.start,
              onChanged: (v) => onChanged(e.copyWith(start: v)),
            ),
            TimingField(
              label: context.l10n.focusTransitionS,
              value: e.transition,
              min: FocusLimits.minTransition,
              max: FocusLimits.maxTransition,
              onChanged: (v) => onChanged(e.copyWith(transition: v)),
            ),
            TimingField(
              label: context.l10n.focusHoldS,
              value: e.hold,
              max: FocusLimits.maxHold,
              onChanged: (v) => onChanged(e.copyWith(hold: v)),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: AppText(context.l10n.returnStartingCamera),
              value: e.returnToStart,
              onChanged: (v) => onChanged(e.copyWith(returnToStart: v)),
            ),
            if (e.returnToStart)
              TimingField(
                label: context.l10n.returnTransitionS,
                value: e.returnTransition,
                min: FocusLimits.minTransition,
                max: FocusLimits.maxTransition,
                onChanged: (v) => onChanged(e.copyWith(returnDuration: v)),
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
                  AppText(context.l10n.effectEndsAt),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: AppText.title(
                      '${e.end.toStringAsFixed(2)} ${context.l10n.secondsUnit}',
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (!e.returnToStart)
              AppText(
                context
                    .l10n
                    .cameraStaysFocusedUntilSceneEndsLaterCameraEffectsNotAllowed,
              ),
            AppText.caption(
              context
                  .l10n
                  .framingCapturedWhenAppliedMovingElementsChangingTimingUngroupingDoesNotChange,
            ),
            if (editing)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: AppText(context.l10n.enableFocusEffect),
                subtitle: AppText(context.l10n.disableWithoutRemovingSettings),
                value: e.enabled,
                onChanged: (v) => onChanged(e.copyWith(enabled: v)),
              ),
          ],
        ),
      ),
    );
  }
}
