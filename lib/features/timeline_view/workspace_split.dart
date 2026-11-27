import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../l10n/app_strings.dart';

class WorkspaceHeightCubit extends Cubit<double> {
  WorkspaceHeightCubit() : super(360) {
    _load();
  }
  static const preferenceKey = 'editor.timelineHeight';
  bool _edited = false;
  final _prefs = SharedPreferencesAsync();
  Future<void> _pending = Future.value();
  Future<void> _load() async {
    try {
      final height = await _prefs.getDouble(preferenceKey);
      if (!isClosed && !_edited && height != null && height.isFinite) {
        emit(height.clamp(220, 800));
      }
    } catch (_) {
      /* A preference failure never blocks editing. */
    }
  }

  void resize(double height) {
    _edited = true;
    emit(height.clamp(220, 800));
  }

  Future<void> save() {
    final height = state;
    _pending = _pending.then((_) async {
      if (isClosed) return;
      try {
        await _prefs.setDouble(preferenceKey, height);
      } catch (_) {
        /* Session layout still works without persistence. */
      }
    });
    return _pending;
  }
}

/// Owns layout preference only; resizing cannot touch either camera or document.
class WorkspaceSplit extends StatefulWidget {
  const WorkspaceSplit({
    super.key,
    required this.canvas,
    required this.timeline,
    this.minTimelineHeight = 220,
  });
  final Widget canvas, timeline;
  final double minTimelineHeight;
  @override
  State<WorkspaceSplit> createState() => _WorkspaceSplitState();
}

class _WorkspaceSplitState extends State<WorkspaceSplit> {
  final heights = WorkspaceHeightCubit();
  final handleFocus = FocusNode();
  bool hover = false, focused = false;
  @override
  void dispose() {
    handleFocus.dispose();
    heights.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final max = math.max(220.0, box.maxHeight - 188);
      final min = math.min(widget.minTimelineHeight, max);
      return BlocBuilder<WorkspaceHeightCubit, double>(
        bloc: heights,
        builder: (context, height) {
          final actual = height.clamp(min, max);
          void adjust(double delta) {
            heights.resize((actual + delta).clamp(min, max));
          }

          final colors = Theme.of(context).colorScheme;
          return Column(
            children: [
              Expanded(child: widget.canvas),
              Focus(
                focusNode: handleFocus,
                onFocusChange: (v) => setState(() => focused = v),
                onKeyEvent: (_, event) {
                  if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
                    return KeyEventResult.ignored;
                  }
                  if (event.logicalKey == LogicalKeyboardKey.arrowUp ||
                      event.logicalKey == LogicalKeyboardKey.arrowDown) {
                    adjust(
                      event.logicalKey == LogicalKeyboardKey.arrowUp ? 24 : -24,
                    );
                    unawaited(heights.save());
                    return KeyEventResult.handled;
                  }
                  return KeyEventResult.ignored;
                },
                child: Semantics(
                  label: context.tr('Resize timeline'),
                  slider: true,
                  onIncrease: () {
                    adjust(24);
                    unawaited(heights.save());
                  },
                  onDecrease: () {
                    adjust(-24);
                    unawaited(heights.save());
                  },
                  child: Tooltip(
                    message: context.tr(
                      'Drag to resize · arrow keys when focused',
                    ),
                    child: MouseRegion(
                      cursor: SystemMouseCursors.resizeUpDown,
                      onEnter: (_) => setState(() => hover = true),
                      onExit: (_) => setState(() => hover = false),
                      child: GestureDetector(
                        key: const ValueKey('timeline-divider'),
                        onTap: handleFocus.requestFocus,
                        onVerticalDragStart: (_) => handleFocus.requestFocus(),
                        behavior: HitTestBehavior.opaque,
                        onVerticalDragUpdate: (d) => adjust(-d.delta.dy),
                        onVerticalDragEnd: (_) => unawaited(heights.save()),
                        child: Container(
                          height: 18,
                          color: hover || focused
                              ? colors.primaryContainer
                              : colors.surfaceContainerHigh,
                          child: Center(
                            child: Container(
                              width: 64,
                              height: 3,
                              decoration: BoxDecoration(
                                color: hover || focused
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
              SizedBox(height: actual, child: widget.timeline),
            ],
          );
        },
      );
    },
  );
}
