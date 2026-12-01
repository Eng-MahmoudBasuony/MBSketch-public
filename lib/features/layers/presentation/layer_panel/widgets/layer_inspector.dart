import 'package:flutter/material.dart';

import '../../../../editor/application/editor_cubit.dart';
import '../../../../../core/document/domain/project.dart';
import '../../../../../core/document/domain/image_element.dart';
import '../../../../../l10n/app_strings.dart';
import 'layer_timing_fields.dart';
import 'selected_graphic_geometry_fields.dart';
import '../../../../design_system/presentation/fields/numeric_field.dart';
import '../../../../design_system/presentation/widgets/project_ink_palette.dart';
import '../../../../drawing/domain/drawing_geometry.dart';
import '../layer_panel_cubit.dart';
import '../../../domain/layer_operations.dart';
import 'layer_artwork_preview.dart';
import 'layer_batch_fields.dart';
import '../../element_exit/element_exit_dialog.dart';

class LayerInspector extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final selected = state.scene.graphics
        .where((g) => state.selection.contains(g.id))
        .toList();
    if (selected.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Text(
            context.tr('Select an element to inspect.'),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    final navigation = panel.state;
    final member = selected
        .where((g) => g.id == navigation.memberId)
        .firstOrNull;
    final graphic = selected.length == 1 ? selected.single : member;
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
                child: Text(
                  '${context.tr(graphic == null ? 'Batch edit' : 'Element properties')}${graphic == null ? ' (${selected.length})' : ''}',
                  textAlign: TextAlign.left,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              if (selected.length > 1)
                PopupMenuButton<String>(
                  tooltip: context.tr('Inspect one element'),
                  onSelected: (id) => panel.inspect(id.isEmpty ? null : id),
                  icon: const Icon(Icons.manage_search, size: 20),
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      value: '',
                      child: Text(context.tr('Entire selection')),
                    ),
                    for (final g in selected)
                      PopupMenuItem(value: g.id, child: Text(g.name)),
                  ],
                ),
            ],
          ),
          if (graphic != null) ...[
            Text(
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
                  label: Text(
                    context.tr(switch (tab) {
                      LayerInspectorTab.timing => 'Timing',
                      LayerInspectorTab.position => 'Position',
                      LayerInspectorTab.appearance => 'Appearance',
                    }),
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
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
              title: Text(context.tr('Advanced')),
              children: [
                ListTile(
                  title: Text(context.tr('After drawing')),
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
          OutlinedButton.icon(
            onPressed: state.busy
                ? null
                : () => onPreview(
                    graphic == null ? state.selection : {graphic.id},
                  ),
            icon: const Icon(Icons.play_arrow, size: 18),
            label: Text(
              context.tr('Preview element drawing'),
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
          OutlinedButton.icon(
            onPressed: g.locked ? null : () => onImage(g),
            icon: const Icon(Icons.crop, size: 16),
            label: Text(context.tr('Image settings')),
          ),
        if (g.text != null)
          TextButton(
            onPressed: () => onText(g),
            child: Text(context.tr('Edit Text')),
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
              Text(context.tr('Stroke color')),
              ProjectInkPalette(
                selected: style.color,
                onChanged: (v) => panel.color(g, v),
              ),
              NumericField(
                label: 'Stroke width',
                value: style.width,
                onChanged: (v) => panel.stroke(g, v),
              ),
            ] else if (g.text == null && ImageElement.of(g) == null)
              Text(context.tr('This artwork keeps its original appearance.')),
          ],
        ),
      },
    );
  }

  Widget _start(BuildContext context, Graphic g) {
    final plan = state.plan;
    if (plan == null || state.sceneIndex >= plan.segments.length) {
      return const SizedBox.shrink();
    }
    final segment = plan.segments[state.sceneIndex];
    final cue = segment.plan.graphics
        .where((p) => p.graphic.id == g.id)
        .firstOrNull;
    if (cue == null) return const SizedBox.shrink();
    final start = segment.contentStart + cue.start;
    final text =
        '${(start ~/ 60).toString().padLeft(2, '0')}:${(start % 60).toStringAsFixed(1).padLeft(4, '0')}';
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.tr('Starts at {time}').replaceAll('{time}', text),
            textAlign: TextAlign.left,
            style: Theme.of(context).textTheme.labelSmall,
          ),
          if (cue.exit case final exit?)
            Text(
              context
                  .tr('Exit {start}s → {end}s')
                  .replaceAll(
                    '{start}',
                    (segment.contentStart + exit.start).toStringAsFixed(2),
                  )
                  .replaceAll(
                    '{end}',
                    (segment.contentStart + exit.end).toStringAsFixed(2),
                  ),
              style: Theme.of(context).textTheme.labelSmall,
            ),
        ],
      ),
    );
  }
}
