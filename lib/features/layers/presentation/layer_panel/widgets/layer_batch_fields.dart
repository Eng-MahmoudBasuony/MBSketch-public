import 'package:flutter/material.dart';

import '../../../../editor/domain/document/editor_cubit.dart';
import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/fields/numeric_field.dart';
import '../layer_panel_cubit.dart';
import '../../../domain/layer_operations.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/typography/app_text.dart';

class LayerBatchFields extends StatefulWidget {
  const LayerBatchFields({
    super.key,
    required this.editor,
    required this.ids,
    required this.tab,
  });
  final EditorCubit editor;
  final Set<String> ids;
  final LayerInspectorTab tab;
  @override
  State<LayerBatchFields> createState() => _LayerBatchFieldsState();
}

class _LayerBatchFieldsState extends State<LayerBatchFields> {
  static const initialOffset = .5;
  LayerProperty property = LayerProperty.delay;
  LayerAdjustment mode = LayerAdjustment.add;
  double value = initialOffset;
  bool valid = true;
  @override
  void initState() {
    super.initState();
    if (widget.tab == LayerInspectorTab.position) property = LayerProperty.x;
  }

  @override
  void didUpdateWidget(LayerBatchFields old) {
    super.didUpdateWidget(old);
    if (old.tab != widget.tab) {
      property = widget.tab == LayerInspectorTab.position
          ? LayerProperty.x
          : LayerProperty.delay;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.tab == LayerInspectorTab.appearance) {
      return AppText(context.l10n.inspectOneElementEditAppearance);
    }
    final properties = widget.tab == LayerInspectorTab.timing
        ? [LayerProperty.delay, LayerProperty.duration]
        : [
            LayerProperty.x,
            LayerProperty.y,
            LayerProperty.width,
            LayerProperty.height,
            LayerProperty.rotation,
          ];
    String label(LayerProperty p) => switch (p) {
      LayerProperty.delay => 'Delay (s)',
      LayerProperty.duration => 'Duration (s)',
      LayerProperty.x => 'X',
      LayerProperty.y => 'Y',
      LayerProperty.width => 'Width',
      LayerProperty.height => 'Height',
      LayerProperty.rotation => 'Rotation (°)',
    };
    final values = widget.editor.state.scene.graphics
        .where((g) => widget.ids.contains(g.id))
        .map((g) => LayerOperations.value(g, property))
        .toSet();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppText(
          values.length > 1
              ? context.l10n.mixedValues
              : values.firstOrNull?.toStringAsFixed(2) ?? '',
          style: Theme.of(context).textTheme.labelSmall,
        ),
        DropdownButton<LayerProperty>(
          isExpanded: true,
          value: property,
          items: [
            for (final p in properties)
              DropdownMenuItem(
                value: p,
                child: AppText(context.localizeMessage(label(p))),
              ),
          ],
          onChanged: (v) => setState(() => property = v!),
        ),
        DropdownButton<LayerAdjustment>(
          isExpanded: true,
          value: mode,
          items: [
            for (final m in LayerAdjustment.values)
              DropdownMenuItem(
                value: m,
                child: AppText(
                  (m == LayerAdjustment.add
                      ? context.l10n.addOffset
                      : context.l10n.setValue),
                ),
              ),
          ],
          onChanged: (v) => setState(() => mode = v!),
        ),
        NumericField(
          label: context.l10n.adjustment,
          value: value,
          onChanged: (v) => value = v,
          validator: (text) => double.tryParse(text ?? '')?.isFinite == true
              ? null
              : context.l10n.enterFiniteNumber,
          onValidityChanged: (v) {
            if (valid != v) setState(() => valid = v);
          },
        ),
        AppButton.primary(
          onPressed: !valid
              ? null
              : () => widget.editor.adjustLayers(
                  widget.ids,
                  property,
                  value,
                  adjustment: mode,
                ),
          child: AppText(context.l10n.applySelection),
        ),
        AppText(
          context.l10n.onlySelectedElementsChange,
          style: Theme.of(context).textTheme.labelSmall,
        ),
      ],
    );
  }
}
