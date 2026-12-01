import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../l10n/app_strings.dart';
import '../../../design_system/presentation/panels/resizable_split_view.dart';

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
  @override
  void dispose() {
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
          return ResizableSplitView(
            top: widget.canvas,
            bottom: widget.timeline,
            bottomExtent: height,
            minBottomExtent: min,
            maxBottomExtent: max,
            onExtentChanged: heights.resize,
            onResizeEnd: () => unawaited(heights.save()),
            resizeLabel: context.tr('Resize timeline'),
            resizeHint: context.tr('Drag to resize · arrow keys when focused'),
            dividerKey: const ValueKey('timeline-divider'),
          );
        },
      );
    },
  );
}
