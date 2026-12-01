import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// A controlled vertical split. The caller owns the extent and its persistence;
/// this view owns only the divider's pointer, keyboard and focus interaction.
class ResizableSplitView extends StatefulWidget {
  const ResizableSplitView({
    super.key,
    required this.top,
    required this.bottom,
    required this.bottomExtent,
    required this.minBottomExtent,
    required this.maxBottomExtent,
    required this.onExtentChanged,
    required this.onResizeEnd,
    required this.resizeLabel,
    required this.resizeHint,
    this.dividerKey,
  }) : assert(
         bottomExtent > double.negativeInfinity &&
             bottomExtent < double.infinity,
       ),
       assert(minBottomExtent >= 0 && minBottomExtent < double.infinity),
       assert(
         maxBottomExtent >= minBottomExtent &&
             maxBottomExtent < double.infinity,
       );

  final Widget top, bottom;
  final double bottomExtent, minBottomExtent, maxBottomExtent;
  final ValueChanged<double> onExtentChanged;
  final VoidCallback onResizeEnd;
  final String resizeLabel, resizeHint;
  final Key? dividerKey;

  @override
  State<ResizableSplitView> createState() => _ResizableSplitViewState();
}

class _ResizableSplitViewState extends State<ResizableSplitView> {
  static const _keyboardStep = 24.0;
  static const _dividerHeight = 18.0;
  static const _gripWidth = 64.0;
  static const _gripHeight = 3.0;
  final _handleFocus = FocusNode();
  bool _hover = false, _focused = false;

  @override
  void dispose() {
    _handleFocus.dispose();
    super.dispose();
  }

  double get _actual =>
      widget.bottomExtent.clamp(widget.minBottomExtent, widget.maxBottomExtent);

  void _adjust(double delta) => widget.onExtentChanged(
    (_actual + delta).clamp(widget.minBottomExtent, widget.maxBottomExtent),
  );

  void _step(double delta) {
    _adjust(delta);
    widget.onResizeEnd();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      children: [
        Expanded(child: widget.top),
        Focus(
          focusNode: _handleFocus,
          onFocusChange: (value) => setState(() => _focused = value),
          onKeyEvent: (_, event) {
            if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
              return KeyEventResult.ignored;
            }
            if (event.logicalKey == LogicalKeyboardKey.arrowUp ||
                event.logicalKey == LogicalKeyboardKey.arrowDown) {
              _step(
                event.logicalKey == LogicalKeyboardKey.arrowUp
                    ? _keyboardStep
                    : -_keyboardStep,
              );
              return KeyEventResult.handled;
            }
            return KeyEventResult.ignored;
          },
          child: Semantics(
            label: widget.resizeLabel,
            slider: true,
            onIncrease: () => _step(_keyboardStep),
            onDecrease: () => _step(-_keyboardStep),
            child: Tooltip(
              message: widget.resizeHint,
              child: MouseRegion(
                cursor: SystemMouseCursors.resizeUpDown,
                onEnter: (_) => setState(() => _hover = true),
                onExit: (_) => setState(() => _hover = false),
                child: GestureDetector(
                  key: widget.dividerKey,
                  onTap: _handleFocus.requestFocus,
                  onVerticalDragStart: (_) => _handleFocus.requestFocus(),
                  behavior: HitTestBehavior.opaque,
                  onVerticalDragUpdate: (details) => _adjust(-details.delta.dy),
                  onVerticalDragEnd: (_) => widget.onResizeEnd(),
                  child: Container(
                    height: _dividerHeight,
                    color: _hover || _focused
                        ? colors.primaryContainer
                        : colors.surfaceContainerHigh,
                    child: Center(
                      child: Container(
                        width: _gripWidth,
                        height: _gripHeight,
                        decoration: BoxDecoration(
                          color: _hover || _focused
                              ? colors.primary
                              : colors.outline,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        SizedBox(height: _actual, child: widget.bottom),
      ],
    );
  }
}
