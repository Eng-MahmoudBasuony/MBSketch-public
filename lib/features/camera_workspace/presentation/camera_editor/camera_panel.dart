import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/document/domain/project.dart';
import '../../../../l10n/app_strings.dart';
import '../../../design_system/presentation/widgets/timing_field.dart';
import 'camera_draft_cubit.dart';
import '../../../focus/domain/focus_targets.dart';

class CameraPanel extends StatefulWidget {
  const CameraPanel({
    super.key,
    required this.draft,
    required this.onCancel,
    required this.onSave,
    required this.onDelete,
    required this.onPreview,
    required this.onCurrentView,
    this.previewing = false,
  });
  final CameraDraftCubit draft;
  final VoidCallback onCancel, onSave, onDelete, onPreview, onCurrentView;
  final bool previewing;
  @override
  State<CameraPanel> createState() => _CameraPanelState();
}

class _CameraPanelState extends State<CameraPanel> {
  final form = GlobalKey<FormState>();
  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<CameraDraftCubit, CameraDraftState>(
    bloc: widget.draft,
    builder: (context, state) {
      final f = state.focus, m = state.move;
      Widget number(
        String label,
        double value,
        ValueChanged<double> change, {
        double min = 0,
        double max = double.infinity,
      }) => TimingField(
        enabled: !widget.previewing,
        label: label,
        value: value,
        onChanged: change,
        min: min,
        max: max,
      );
      return Material(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Text(
                    context.tr('Camera'),
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: context.tr('Back to library'),
                    onPressed: widget.onCancel,
                    icon: const Icon(Icons.arrow_back),
                  ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Form(
                  key: form,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SegmentedButton<CameraCreationMode>(
                        segments: [
                          ButtonSegment(
                            value: CameraCreationMode.focus,
                            label: Text(context.tr('Focus on elements')),
                            enabled:
                                widget.draft.targets.isNotEmpty || f != null,
                          ),
                          ButtonSegment(
                            value: CameraCreationMode.free,
                            label: Text(context.tr('Free movement')),
                          ),
                        ],
                        selected: {state.mode},
                        onSelectionChanged: widget.previewing
                            ? null
                            : (v) => widget.draft.mode(v.single),
                        showSelectedIcon: false,
                      ),
                      const SizedBox(height: 16),
                      if (f != null) ...[
                        Text(
                          widget.draft.scene.graphics
                              .where((g) => f.targetIds.contains(g.id))
                              .map((g) => g.name)
                              .join(' · '),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        OutlinedButton.icon(
                          key: const ValueKey('focus-refresh-framing'),
                          onPressed:
                              widget.previewing ||
                                  !FocusTargets(
                                    widget.draft.scene,
                                    f.targetIds,
                                  ).canRefresh
                              ? null
                              : widget.draft.refreshFraming,
                          icon: const Icon(Icons.refresh),
                          label: Text(
                            context.tr('Update framing from elements'),
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      SegmentedButton<bool>(
                        segments: [
                          ButtonSegment(
                            value: false,
                            label: Text(context.tr('Start frame')),
                          ),
                          ButtonSegment(
                            value: true,
                            label: Text(context.tr('End frame')),
                          ),
                        ],
                        selected: {state.endFrame},
                        onSelectionChanged: widget.previewing
                            ? null
                            : (v) => widget.draft.selectFrame(v.single),
                        showSelectedIcon: false,
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed:
                            widget.previewing || (f != null && !state.endFrame)
                            ? null
                            : widget.onCurrentView,
                        icon: const Icon(Icons.fit_screen),
                        label: Text(context.tr('Use current view')),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        context.tr(
                          'Camera times are relative to the current scene.',
                        ),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        context.tr(
                          'Framing preview shows completed artwork. Scene playback keeps the drawing timing.',
                        ),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 8),
                      number(
                        'Start time (s)',
                        f?.start ?? m.start,
                        (v) => widget.draft.timing(start: v),
                        max: f == null ? double.infinity : FocusLimits.maxStart,
                      ),
                      number(
                        'Movement duration (s)',
                        f?.transition ?? m.end - m.start,
                        (v) => widget.draft.timing(duration: v),
                        min: f == null ? 0 : FocusLimits.minTransition,
                        max: f == null
                            ? double.infinity
                            : FocusLimits.maxTransition,
                      ),
                      if (f != null) ...[
                        number(
                          'Focus hold (s)',
                          f.hold,
                          (v) => widget.draft.timing(hold: v),
                          max: FocusLimits.maxHold,
                        ),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(context.tr('Return to previous view')),
                          value: f.returnToStart,
                          onChanged: widget.previewing
                              ? null
                              : (v) => widget.draft.timing(returning: v),
                        ),
                        number(
                          'Return transition (s)',
                          f.returnTransition,
                          (v) => widget.draft.timing(returnDuration: v),
                          min: FocusLimits.minTransition,
                          max: FocusLimits.maxTransition,
                        ),
                        number(
                          'Space around selection',
                          f.padding,
                          (v) => widget.draft.padding(v),
                          max: FocusLimits.maxPadding,
                        ),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(context.tr('Enabled')),
                          value: f.enabled,
                          onChanged: widget.previewing
                              ? null
                              : widget.draft.enabled,
                        ),
                      ] else ...[
                        DropdownButtonFormField<CameraEase>(
                          initialValue: m.ease,
                          decoration: InputDecoration(
                            labelText: context.tr('Easing'),
                          ),
                          items: [
                            for (final ease in CameraEase.values)
                              DropdownMenuItem(
                                value: ease,
                                child: Text(
                                  context.tr(
                                    [
                                      'Linear',
                                      'Ease In',
                                      'Ease Out',
                                      'Ease In Out',
                                    ][ease.index],
                                  ),
                                ),
                              ),
                          ],
                          onChanged: widget.previewing
                              ? null
                              : (v) {
                                  if (v != null) widget.draft.easing(v);
                                },
                        ),
                        const SizedBox(height: 12),
                        ExpansionTile(
                          title: Text(context.tr('Advanced')),
                          children: [
                            number(
                              'Start focus X',
                              m.fromX,
                              (v) => widget.draft.coordinates(fromX: v),
                              min: double.negativeInfinity,
                            ),
                            number(
                              'Start focus Y',
                              m.fromY,
                              (v) => widget.draft.coordinates(fromY: v),
                              min: double.negativeInfinity,
                            ),
                            number(
                              'Start zoom',
                              m.fromZoom,
                              (v) => widget.draft.coordinates(fromZoom: v),
                              min: FocusLimits.minZoom,
                            ),
                            number(
                              'End focus X',
                              m.toX,
                              (v) => widget.draft.coordinates(toX: v),
                              min: double.negativeInfinity,
                            ),
                            number(
                              'End focus Y',
                              m.toY,
                              (v) => widget.draft.coordinates(toY: v),
                              min: double.negativeInfinity,
                            ),
                            number(
                              'End zoom',
                              m.toZoom,
                              (v) => widget.draft.coordinates(toZoom: v),
                              min: FocusLimits.minZoom,
                            ),
                          ],
                        ),
                      ],
                      if (state.error != null)
                        Text(
                          context.tr(state.error!),
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      const SizedBox(height: 12),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  OutlinedButton.icon(
                    onPressed: state.error == null
                        ? () {
                            if (form.currentState!.validate()) {
                              widget.onPreview();
                            }
                          }
                        : null,
                    icon: Icon(
                      widget.previewing ? Icons.stop : Icons.play_arrow,
                    ),
                    label: Text(
                      context.tr(
                        widget.previewing ? 'Stop Preview' : 'Preview movement',
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton(
                          onPressed: state.error == null && !widget.previewing
                              ? () {
                                  if (form.currentState!.validate()) {
                                    widget.onSave();
                                  }
                                }
                              : null,
                          child: Text(context.tr('Save movement')),
                        ),
                      ),
                      const SizedBox(width: 8),
                      TextButton(
                        onPressed: widget.onCancel,
                        child: Text(context.tr('Cancel')),
                      ),
                    ],
                  ),
                  if (widget.draft.originalId != null ||
                      widget.draft.originalFocusId != null)
                    TextButton.icon(
                      onPressed: widget.onDelete,
                      icon: const Icon(Icons.delete_outline),
                      label: Text(context.tr('Delete movement')),
                      style: TextButton.styleFrom(
                        foregroundColor: Theme.of(context).colorScheme.error,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );
}
