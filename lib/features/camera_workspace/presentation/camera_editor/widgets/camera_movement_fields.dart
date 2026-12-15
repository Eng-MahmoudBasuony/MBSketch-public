import 'package:flutter/material.dart';

import '../../../../../core/document/domain/project.dart';
import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import '../../../../design_system/presentation/widgets/timing_field.dart';
import '../../../../focus/domain/focus_targets.dart';
import '../camera_draft_cubit.dart';

class CameraMovementFields extends StatelessWidget {
  const CameraMovementFields({
    super.key,
    required this.draft,
    required this.state,
    required this.previewing,
  });
  final CameraDraftCubit draft;
  final CameraDraftState state;
  final bool previewing;

  // TimingField forwards source labels to NumericField, which localizes them
  // at display time. Keep that field identity stable when the locale changes.
  static final _fieldLabels = lookupAppLocalizations(const Locale('en'));

  @override
  Widget build(BuildContext context) {
    final f = state.focus, m = state.move;
    Widget number(
      String label,
      double value,
      ValueChanged<double> change, {
      double min = 0,
      double max = double.infinity,
    }) => TimingField(
      enabled: !previewing,
      label: label,
      value: value,
      onChanged: change,
      min: min,
      max: max,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        number(
          _fieldLabels.startTimeS,
          f?.start ?? m.start,
          (v) => draft.timing(start: v),
          max: f == null ? double.infinity : FocusLimits.maxStart,
        ),
        number(
          _fieldLabels.movementDurationS,
          f?.transition ?? m.end - m.start,
          (v) => draft.timing(duration: v),
          min: f == null ? 0 : FocusLimits.minTransition,
          max: f == null ? double.infinity : FocusLimits.maxTransition,
        ),
        if (f != null) ...[
          number(
            _fieldLabels.focusHoldS,
            f.hold,
            (v) => draft.timing(hold: v),
            max: FocusLimits.maxHold,
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: AppText(context.l10n.returnPreviousView),
            value: f.returnToStart,
            onChanged: previewing ? null : (v) => draft.timing(returning: v),
          ),
          number(
            _fieldLabels.returnTransitionS,
            f.returnTransition,
            (v) => draft.timing(returnDuration: v),
            min: FocusLimits.minTransition,
            max: FocusLimits.maxTransition,
          ),
          number(
            _fieldLabels.spaceAroundSelection,
            f.padding,
            (v) => draft.padding(v),
            max: FocusLimits.maxPadding,
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: AppText(context.l10n.enabled),
            value: f.enabled,
            onChanged: previewing ? null : draft.enabled,
          ),
        ] else ...[
          DropdownButtonFormField<CameraEase>(
            initialValue: m.ease,
            decoration: InputDecoration(labelText: context.l10n.easing),
            items: [
              for (final ease in CameraEase.values)
                DropdownMenuItem(
                  value: ease,
                  child: AppText(switch (ease) {
                    CameraEase.linear => context.l10n.linear,
                    CameraEase.easeIn => context.l10n.easeIn,
                    CameraEase.easeOut => context.l10n.easeOut,
                    CameraEase.easeInOut => context.l10n.easeInOut,
                  }),
                ),
            ],
            onChanged: previewing
                ? null
                : (v) {
                    if (v != null) draft.easing(v);
                  },
          ),
          const SizedBox(height: 12),
          ExpansionTile(
            title: AppText(context.l10n.advanced),
            children: [
              number(
                _fieldLabels.startFocusX,
                m.fromX,
                (v) => draft.coordinates(fromX: v),
                min: double.negativeInfinity,
              ),
              number(
                _fieldLabels.startFocusY,
                m.fromY,
                (v) => draft.coordinates(fromY: v),
                min: double.negativeInfinity,
              ),
              number(
                _fieldLabels.startZoom,
                m.fromZoom,
                (v) => draft.coordinates(fromZoom: v),
                min: FocusLimits.minZoom,
              ),
              number(
                _fieldLabels.endFocusX,
                m.toX,
                (v) => draft.coordinates(toX: v),
                min: double.negativeInfinity,
              ),
              number(
                _fieldLabels.endFocusY,
                m.toY,
                (v) => draft.coordinates(toY: v),
                min: double.negativeInfinity,
              ),
              number(
                _fieldLabels.endZoom,
                m.toZoom,
                (v) => draft.coordinates(toZoom: v),
                min: FocusLimits.minZoom,
              ),
            ],
          ),
        ],
      ],
    );
  }
}
