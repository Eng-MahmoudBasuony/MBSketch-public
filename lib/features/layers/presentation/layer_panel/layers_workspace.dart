import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../editor/domain/document/editor_cubit.dart';
import '../../../../core/document/domain/project.dart';
import '../../../../l10n/app_strings.dart';
import 'layer_reveal_intent.dart';
import 'widgets/revealable_layer_list.dart';
import 'layer_panel_cubit.dart';
import 'layer_catalog.dart';
import 'widgets/layer_inspector.dart';
import '../layer_move/layer_move_dialog.dart';
import 'widgets/layer_controls_theme.dart';
import 'widgets/layer_selection_row.dart';
import '../../../design_system/presentation/buttons/app_button.dart';
import '../../../design_system/presentation/buttons/app_icon_button.dart';
import '../../../design_system/presentation/fields/app_text_field.dart';
import '../../../design_system/presentation/typography/app_text.dart';

part 'widgets/layer_selection_actions.dart';
part 'widgets/layer_search_header.dart';

/// Composition boundary for borrowed editor/artwork/reveal dependencies.
/// Owns only its input controller and layout; no project mutation or planning in
/// build. A stable lazy list remains mounted while the inspector changes tabs.
class LayersWorkspace extends StatefulWidget {
  const LayersWorkspace({
    super.key,
    required this.panel,
    required this.state,
    required this.visible,
    required this.onPreview,
    required this.onReveal,
    required this.onImage,
    required this.onText,
    this.onOrderChoice,
  });
  final LayerPanelCubit panel;
  EditorCubit get editor => panel.editor;
  final EditorState state;
  LayerRevealIntent get reveal => panel.reveal;
  final bool visible;
  final ValueChanged<Set<String>> onPreview, onReveal;
  final ValueChanged<Graphic> onImage, onText;
  final ValueChanged<String>? onOrderChoice;
  @override
  State<LayersWorkspace> createState() => LayersWorkspaceState();
}

class LayersWorkspaceState extends State<LayersWorkspace> {
  LayerPanelCubit get panel => widget.panel;
  late final search = TextEditingController(text: panel.state.query);
  final catalog = LayerCatalog();
  ({
    String sceneId,
    List<String> ids,
    bool visible,
    bool canReorder,
    EditorCubit editor,
    LayerRevealIntent intent,
  })?
  _listInputs;
  Widget? _list;

  static const defaultInspectorHeight = 260.0;
  static const defaultInspectorFraction = .5;
  double? inspectorFraction;
  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    catalog.prepare(widget.state.scene.graphics, panel.state.query);
  }

  @override
  void didUpdateWidget(LayersWorkspace oldWidget) {
    super.didUpdateWidget(oldWidget);
    catalog.prepare(widget.state.scene.graphics, panel.state.query);
  }

  Widget layerList(LayerPanelState navigation) {
    final inputs = (
      sceneId: widget.state.scene.id,
      editor: widget.editor,
      intent: widget.reveal,
      ids: catalog.visibleIds(
        selectionOnly: navigation.selectionOnly,
        selection: widget.state.selection,
      ),
      visible: widget.visible,
      canReorder: navigation.query.isEmpty && !navigation.selectionOnly,
    );
    if (_listInputs == inputs) return _list!;
    _listInputs = inputs;
    final graphics = catalog.byId, positions = catalog.positions;
    _list = RevealableLayerList(
      sceneId: inputs.sceneId,
      ids: inputs.ids,
      intent: widget.reveal,
      visible: inputs.visible,
      onReorderItem: (oldIndex, newIndex) {
        if (inputs.canReorder) {
          widget.editor.reorderLayerRows(oldIndex, newIndex);
        }
      },
      itemBuilder: (ctx, index, anchor) {
        final id = inputs.ids[index], graphic = graphics[id]!;
        return LayerSelectionRow(
          editor: widget.editor,
          graphic: graphic,
          index: index,
          position: positions[id]!,
          anchor: anchor,
          canReorder: inputs.canReorder,
          onSelect: (checkbox) => select(id, checkbox: checkbox),
        );
      },
    );
    return _list!;
  }

  void select(String id, {bool checkbox = false}) {
    if (widget.onOrderChoice case final choose?) {
      choose(id);
      return;
    }
    final keys = HardwareKeyboard.instance;
    panel.select(
      id,
      additive: checkbox || keys.isMetaPressed || keys.isControlPressed,
      range: !checkbox && keys.isShiftPressed,
      rangeOrder: panel.state.selectionOnly
          ? catalog.ids.where(widget.state.selection.contains).toList()
          : catalog.ids,
    );
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: ColoredBox(
      color: Theme.of(context).colorScheme.surface,
      child: BlocConsumer<LayerPanelCubit, LayerPanelState>(
        bloc: panel,
        listener: (_, navigation) {
          catalog.prepare(widget.state.scene.graphics, navigation.query);
          if (search.text != navigation.query) {
            search.value = TextEditingValue(
              text: navigation.query,
              selection: TextSelection.collapsed(
                offset: navigation.query.length,
              ),
            );
          }
        },
        builder: (context, navigation) {
          final s = widget.state;

          return LayoutBuilder(
            builder: (context, box) {
              final selected = s.selection.isNotEmpty;
              // The inspector scrolls independently. Keep a useful list viewport even
              // when timeline resizing makes the tools area short.
              final fixedHeight =
                  100 *
                  math.max(1.0, MediaQuery.textScalerOf(context).scale(1));
              final bodyHeight = math.max(0.0, box.maxHeight - fixedHeight);
              final inspectorHeight = selected
                  ? math.min(
                      inspectorFraction == null
                          ? math.min(
                              defaultInspectorHeight,
                              bodyHeight * defaultInspectorFraction,
                            )
                          : math.max(130.0, bodyHeight * inspectorFraction!),
                      math.max(0.0, bodyHeight - 64),
                    )
                  : math.min(60.0, bodyHeight * .3);
              return LayerControlsTheme(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _LayerSearchHeader(
                      count: s.scene.graphics.length,
                      panel: panel,
                      search: search,
                      navigation: navigation,
                    ),
                    Expanded(child: layerList(navigation)),
                    _LayerSelectionActions(widget.editor, s),
                    if (selected)
                      MouseRegion(
                        cursor: SystemMouseCursors.resizeUpDown,
                        child: GestureDetector(
                          key: const ValueKey('layer-inspector-divider'),
                          behavior: HitTestBehavior.opaque,
                          onVerticalDragUpdate: (d) {
                            if (bodyHeight > 0) {
                              setState(
                                () => inspectorFraction =
                                    ((inspectorHeight - d.delta.dy) /
                                            bodyHeight)
                                        .clamp(.2, .75),
                              );
                            }
                          },
                          child: const SizedBox(
                            height: 5,
                            child: Divider(height: 1),
                          ),
                        ),
                      ),
                    SizedBox(
                      height: inspectorHeight,
                      child: LayerInspector(
                        panel: panel,
                        state: s,
                        onPreview: widget.onPreview,
                        onReveal: widget.onReveal,
                        onImage: widget.onImage,
                        onText: widget.onText,
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    ),
  );
}

enum LayerFilter { all, selection }
