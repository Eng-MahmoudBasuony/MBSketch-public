import 'package:flutter/material.dart';

import '../../../../editor/domain/document/editor_cubit.dart';
import '../../../../../core/document/domain/project.dart';
import '../../../../../core/document/domain/image_element.dart';
import '../../../../../l10n/app_strings.dart';
import 'layer_timing_fields.dart';
import 'selected_graphic_geometry_fields.dart';
import '../../../../design_system/presentation/fields/numeric_field.dart';
import '../../../../design_system/presentation/widgets/project_ink_palette.dart';
import '../../../../drawing/domain/drawing_geometry.dart';
import '../layer_panel_cubit.dart';
import '../layer_inspector_projection.dart';
import '../../../domain/layer_operations.dart';
import 'layer_artwork_preview.dart';
import 'layer_batch_fields.dart';
import '../../element_exit/element_exit_dialog.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/typography/app_text.dart';

class LayerInspector extends StatefulWidget {
  const LayerInspector({
    super.key,
    required this.panel,
    required this.state,
    required this.onPreview,
    required this.onReveal,
    required this.onImage,
    required this.onText,
  });
  final LayerPanelCubit panel;
  final EditorState state;
  final ValueChanged<Graphic> onImage, onText;
  final ValueChanged<Set<String>> onPreview, onReveal;
  @override
  State<LayerInspector> createState() => _LayerInspectorState();
}

class _LayerInspectorState extends State<LayerInspector> {
  final projection = LayerInspectorProjection();
  LayerPanelCubit get panel => widget.panel;
  EditorState get state => widget.state;
  ValueChanged<Graphic> get onImage => widget.onImage;
  ValueChanged<Graphic> get onText => widget.onText;
  ValueChanged<Set<String>> get onPreview => widget.onPreview;
  ValueChanged<Set<String>> get onReveal => widget.onReveal;

  @override
  void initState() {
    super.initState();
    projection.prepare(state, panel.state.memberId);
  }

  @override
  void didUpdateWidget(LayerInspector oldWidget) {
    super.didUpdateWidget(oldWidget);
    projection.prepare(state, panel.state.memberId);
  }

  @override
  Widget build(BuildContext context) {
    final selected = projection.selected;
    if (selected.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: AppText(
            context.l10n.selectElementInspect,
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    final navigation = panel.state;
    final graphic = projection.graphic;
    return SingleChildScrollView(
      key: const ValueKey('layer-inspector-scroll'),
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            textDirection: TextDirection.ltr,
            children: [
              Expanded(
                child: AppText(
                  '${(graphic == null ? context.l10n.batchEdit : context.l10n.elementProperties)}${graphic == null ? ' (${selected.length})' : ''}',
                  textAlign: TextAlign.left,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              if (selected.length > 1)
                PopupMenuButton<String>(
                  tooltip: context.l10n.inspectOneElement,
                  onSelected: (id) => panel.inspect(id.isEmpty ? null : id),
                  icon: const Icon(Icons.manage_search, size: 20),
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      value: '',
                      child: AppText(context.l10n.entireSelection),
                    ),
                    for (final g in selected)
                      PopupMenuItem(value: g.id, child: AppText(g.name)),
                  ],
                ),
            ],
          ),
          if (graphic != null) ...[
            AppText(
              graphic.name,
              textAlign: TextAlign.left,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: Theme.of(context).colorScheme.primary),
            ),
            const SizedBox(height: 6),
            LayerArtworkPreview(
              graphic: graphic,
              artworks: panel.editor.artworks,
              actions: true,
              onReveal: () => onReveal({graphic.id}),
            ),
          ],
          const SizedBox(height: 8),
          SegmentedButton<LayerInspectorTab>(
            showSelectedIcon: false,
            style: const ButtonStyle(
              visualDensity: VisualDensity.compact,
              padding: WidgetStatePropertyAll(
                EdgeInsets.symmetric(horizontal: 8),
              ),
            ),
            segments: [
              for (final tab
                  in Directionality.of(context) == TextDirection.rtl
                      ? LayerInspectorTab.values.reversed
                      : LayerInspectorTab.values)
                ButtonSegment(
                  value: tab,
                  label: AppText(switch (tab) {
                    LayerInspectorTab.timing => context.l10n.timing,
                    LayerInspectorTab.position => context.l10n.position,
                    LayerInspectorTab.appearance => context.l10n.appearance,
                  }, style: Theme.of(context).textTheme.labelSmall),
                ),
            ],
            selected: {navigation.tab},
            onSelectionChanged: (v) => panel.tab(v.single),
          ),
          const SizedBox(height: 8),
          if (graphic == null)
            LayerBatchFields(
              editor: panel.editor,
              ids: state.selection,
              tab: navigation.tab,
            )
          else
            _single(context, graphic, navigation.tab),
          const SizedBox(height: 8),
          Material(
            color: Colors.transparent,
            child: ExpansionTile(
              title: AppText(context.l10n.advanced),
              children: [
                ListTile(
                  title: AppText(context.l10n.afterDrawing),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: state.busy
                      ? null
                      : () => showElementExitDialog(
                          context,
                          panel.editor,
                          graphic == null ? state.selection : {graphic.id},
                        ),
                ),
              ],
            ),
          ),
          AppButton.secondaryIcon(
            onPressed: state.busy
                ? null
                : () => onPreview(
                    graphic == null ? state.selection : {graphic.id},
                  ),
            icon: const Icon(Icons.play_arrow, size: 18),
            label: AppText(
              context.l10n.previewElementDrawing,
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ),
        ],
      ),
    );
  }

  Widget _single(BuildContext context, Graphic g, LayerInspectorTab tab) {
    void edit(LayerProperty property, double value) =>
        panel.edit(g, property, value);
    Widget editButtons() => Wrap(
      spacing: 6,
      children: [
        if (ImageElement.of(g) != null)
          AppButton.secondaryIcon(
            onPressed: g.locked ? null : () => onImage(g),
            icon: const Icon(Icons.crop, size: 16),
            label: AppText(context.l10n.imageSettings),
          ),
        if (g.text != null)
          AppButton.text(
            onPressed: () => onText(g),
            child: AppText(context.l10n.editText),
          ),
      ],
    );
    return KeyedSubtree(
      key: ValueKey('layer-inspector-${g.id}'),
      child: switch (tab) {
        LayerInspectorTab.timing => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LayerTimingFields(
              delay: g.delay,
              duration: g.duration,
              onDelayChanged: (v) => edit(LayerProperty.delay, v),
              onDurationChanged: (v) => edit(LayerProperty.duration, v),
            ),
            _start(context, g),
          ],
        ),
        LayerInspectorTab.position => Column(
          children: [
            SelectedGraphicGeometryFields(
              width: g.width,
              height: g.height,
              rotationDegrees: LayerOperations.value(g, LayerProperty.rotation),
              x: g.x,
              y: g.y,
              onWidthChanged: (v) => edit(LayerProperty.width, v),
              onHeightChanged: (v) => edit(LayerProperty.height, v),
              onRotationChanged: (v) => edit(LayerProperty.rotation, v),
              onXChanged: (v) => edit(LayerProperty.x, v),
              onYChanged: (v) => edit(LayerProperty.y, v),
            ),
            editButtons(),
          ],
        ),
        LayerInspectorTab.appearance => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            editButtons(),
            if (DrawingGeometry.styleOf(g) case final style?) ...[
              AppText(context.l10n.strokeColor),
              ProjectInkPalette(
                selected: style.color,
                onChanged: (v) => panel.color(g, v),
              ),
              NumericField(
                label: context.l10n.strokeWidth,
                value: style.width,
                onChanged: (v) => panel.stroke(g, v),
              ),
            ] else if (g.text == null && ImageElement.of(g) == null)
              AppText(context.l10n.artworkKeepsOriginalAppearance),
          ],
        ),
      },
    );
  }

  Widget _start(BuildContext context, Graphic g) {
    final text = projection.startsAt;
    if (text == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppText(
            context.l10n.startsAt(text),
            textAlign: TextAlign.left,
            style: Theme.of(context).textTheme.labelSmall,
          ),
          if (projection.exitStart case final exitStart?)
            AppText(
              context.l10n.exitSS(exitStart, projection.exitEnd!),
              style: Theme.of(context).textTheme.labelSmall,
            ),
        ],
      ),
    );
  }
}
