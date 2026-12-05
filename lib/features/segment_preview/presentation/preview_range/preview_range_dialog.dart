import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/rendering/timeline.dart';
import '../../../../l10n/app_strings.dart';
import '../../../design_system/presentation/widgets/timing_field.dart';
import '../../domain/preview_range.dart';
import '../../../design_system/presentation/buttons/app_button.dart';
import '../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../design_system/presentation/fields/app_text_field.dart';
import '../../../design_system/presentation/typography/app_text.dart';

class PreviewRangeDialog extends StatefulWidget {
  const PreviewRangeDialog({
    super.key,
    required this.plan,
    required this.sceneIndex,
    required this.selection,
    required this.initial,
    this.resolveMargins,
    this.showMargins = true,
  });
  final ProjectPlan plan;
  final int sceneIndex;
  final Set<String> selection;
  final PreviewRange initial;
  final PreviewRange Function(double before, double after)? resolveMargins;
  final bool showMargins;
  @override
  State<PreviewRangeDialog> createState() => _PreviewRangeDialogState();
}

class _PreviewRangeDialogState extends State<PreviewRangeDialog> {
  late PreviewRange range = widget.initial;
  late final start = TextEditingController(
    text: range.start.toStringAsFixed(2),
  );
  late final end = TextEditingController(text: range.end.toStringAsFixed(2));
  final form = GlobalKey<FormState>();
  late double before = range.before, after = range.after;
  late RangeValues window = zoomed(range);
  String? error;
  RangeValues zoomed(PreviewRange r) {
    final span = math.max(1.0, r.duration * 3);
    final center = (r.start + r.end) / 2;
    return RangeValues(
      math.max(0, center - span / 2),
      math.min(widget.plan.duration, center + span / 2),
    );
  }

  void setRange(PreviewRange next, {bool fit = false}) => setState(() {
    range = next;
    error = null;
    start.text = range.start.toStringAsFixed(2);
    end.text = range.end.toStringAsFixed(2);
    if (fit || next.start < window.start || next.end > window.end) {
      window = zoomed(next);
    }
  });
  void typed() {
    final a = double.tryParse(start.text), b = double.tryParse(end.text);
    if (a == null ||
        b == null ||
        !a.isFinite ||
        !b.isFinite ||
        a < 0 ||
        b > widget.plan.duration + .005 + 1e-9 ||
        b - a < .1 - 1e-9) {
      return;
    }
    setState(() {
      range = range.copyWith(start: a, end: b).bounded(widget.plan.duration);
      error = null;
      window = zoomed(range);
    });
  }

  void margins() {
    try {
      setRange(
        widget.resolveMargins?.call(before, after) ??
            PreviewRange.selected(
              widget.plan,
              widget.sceneIndex,
              widget.selection,
              before: before,
              after: after,
              loop: range.loop,
            ),
        fit: true,
      );
    } on FormatException catch (e) {
      setState(() => error = context.localizeMessage(e.message));
    }
  }

  @override
  void dispose() {
    start.dispose();
    end.dispose();
    super.dispose();
  }

  Widget endpoint(
    String label,
    TextEditingController controller,
    bool isStart,
  ) => AppTextField.form(
    controller: controller,
    textDirection: TextDirection.ltr,
    decoration: InputDecoration(
      labelText: context.localizeMessage(label),
      suffixText: context.l10n.secondsUnit,
    ),
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    onChanged: (_) => typed(),
    validator: (text) {
      final v = double.tryParse(text ?? '');
      if (v == null ||
          !v.isFinite ||
          v < 0 ||
          v > widget.plan.duration + .005 + 1e-9) {
        return context.l10n.enterValidTime;
      }
      final a = double.tryParse(start.text), b = double.tryParse(end.text);
      if (!isStart &&
          a != null &&
          a.isFinite &&
          a >= 0 &&
          b != null &&
          b - a < .1 - 1e-9) {
        return context.l10n.previewEndMustFollowStart;
      }
      return null;
    },
  );
  @override
  Widget build(BuildContext context) => AppDialog.alert(
    title: Row(
      children: [
        const Icon(Icons.play_circle_outline),
        const SizedBox(width: 12),
        Expanded(child: AppText(context.l10n.previewSelectedSegment)),
      ],
    ),
    content: SizedBox(
      width: 480,
      child: SingleChildScrollView(
        child: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppText(
                context.l10n.temporaryPlaybackAudio,
                style: TextStyle(color: Theme.of(context).colorScheme.primary),
              ),
              const SizedBox(height: 8),
              AppText.caption(
                context.l10n.temporaryPlaybackRangeProjectExportStayUnchanged,
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(child: endpoint('Range start', start, true)),
                  const SizedBox(width: 12),
                  Expanded(child: endpoint('Range end', end, false)),
                ],
              ),
              const SizedBox(height: 12),
              Directionality(
                textDirection: TextDirection.ltr,
                child: RangeSlider(
                  values: RangeValues(range.start, range.end),
                  min: window.start,
                  max: window.end,
                  labels: RangeLabels(
                    range.start.toStringAsFixed(2),
                    range.end.toStringAsFixed(2),
                  ),
                  semanticFormatterCallback: (v) =>
                      '${v.toStringAsFixed(2)} ${context.l10n.secondsUnit}',
                  onChanged: (v) {
                    if (v.end - v.start >= .1 - 1e-9) {
                      setRange(range.copyWith(start: v.start, end: v.end));
                    }
                  },
                ),
              ),
              Wrap(
                spacing: 8,
                children: [
                  AppButton.textIcon(
                    onPressed: () => setState(() => window = zoomed(range)),
                    icon: const Icon(Icons.zoom_in),
                    label: AppText(context.l10n.fitRange),
                  ),
                  AppButton.text(
                    onPressed: () => setState(
                      () => window = RangeValues(0, widget.plan.duration),
                    ),
                    child: AppText(context.l10n.fullTimeline),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (widget.showMargins)
                ExpansionTile(
                  maintainState: true,
                  tilePadding: EdgeInsets.zero,
                  title: AppText(context.l10n.timeAroundSelection),
                  children: [
                    TimingField(
                      label: context.l10n.beforeSelectionS,
                      value: before,
                      max: 30,
                      onChanged: (v) {
                        before = v;
                        margins();
                      },
                    ),
                    TimingField(
                      label: context.l10n.afterSelectionS,
                      value: after,
                      max: 30,
                      onChanged: (v) {
                        after = v;
                        margins();
                      },
                    ),
                  ],
                ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: AppText(context.l10n.loopSegment),
                subtitle: AppText(
                  (range.loop ? context.l10n.loopOn : context.l10n.loopOff),
                ),
                value: range.loop,
                onChanged: (v) =>
                    setState(() => range = range.copyWith(loop: v)),
              ),
              if (error != null)
                AppText(
                  error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
            ],
          ),
        ),
      ),
    ),
    actions: [
      AppButton.text(
        onPressed: () => Navigator.pop(context),
        child: AppText(context.l10n.cancel),
      ),
      AppButton.primaryIcon(
        onPressed: () {
          if (form.currentState!.validate() && error == null) {
            Navigator.pop(context, range.bounded(widget.plan.duration));
          }
        },
        icon: const Icon(Icons.play_arrow),
        label: AppText(context.l10n.preview),
      ),
    ],
  );
}
