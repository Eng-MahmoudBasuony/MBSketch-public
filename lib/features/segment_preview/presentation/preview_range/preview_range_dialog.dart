import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/rendering/timeline.dart';
import '../../../../l10n/app_strings.dart';
import '../../../design_system/presentation/widgets/timing_field.dart';
import '../../domain/preview_range.dart';
import 'preview_range_cubit.dart';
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
  late final draft = PreviewRangeCubit(
    plan: widget.plan,
    sceneIndex: widget.sceneIndex,
    selection: widget.selection,
    initial: widget.initial,
    resolveMargins: widget.resolveMargins,
  );
  PreviewRange get range => draft.state.range;
  double get before => draft.state.before;
  double get after => draft.state.after;
  String? get error => draft.state.error;
  late final start = TextEditingController(
    text: range.start.toStringAsFixed(2),
  );
  late final end = TextEditingController(text: range.end.toStringAsFixed(2));
  final form = GlobalKey<FormState>();
  late RangeValues window = zoomed(range);
  RangeValues zoomed(PreviewRange r) {
    final span = math.max(1.0, r.duration * 3);
    final center = (r.start + r.end) / 2;
    return RangeValues(
      math.max(0, center - span / 2),
      math.min(widget.plan.duration, center + span / 2),
    );
  }

  void synchronizeFields({bool fit = false}) {
    start.text = range.start.toStringAsFixed(2);
    end.text = range.end.toStringAsFixed(2);
    if (fit || range.start < window.start || range.end > window.end) {
      window = zoomed(range);
    }
  }

  void typed() {
    if (draft.typed(start.text, end.text)) {
      setState(() => window = zoomed(range));
    }
  }

  void margins({double? before, double? after}) => setState(() {
    draft.margins(before: before, after: after);
    if (error == null) synchronizeFields(fit: true);
  });

  @override
  void dispose() {
    unawaited(draft.close());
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
    validator: (text) => switch (draft.validateEndpoint(
      text,
      isStart: isStart,
      startText: start.text,
    )) {
      PreviewEndpointError.invalidTime => context.l10n.enterValidTime,
      PreviewEndpointError.endBeforeStart =>
        context.l10n.previewEndMustFollowStart,
      null => null,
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
                    if (draft.slide(v.start, v.end)) {
                      setState(synchronizeFields);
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
                      onChanged: (v) => margins(before: v),
                    ),
                    TimingField(
                      label: context.l10n.afterSelectionS,
                      value: after,
                      max: 30,
                      onChanged: (v) => margins(after: v),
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
                onChanged: (v) => setState(() => draft.loop(v)),
              ),
              if (error != null)
                AppText(
                  context.localizeMessage(error!),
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
            Navigator.pop(context, draft.finish());
          }
        },
        icon: const Icon(Icons.play_arrow),
        label: AppText(context.l10n.preview),
      ),
    ],
  );
}
