import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../layer_reveal_intent.dart';

/// A short edge-aligned movement. Reduced motion skips animation, not validation.
abstract final class LayerRevealPolicy {
  static const duration = Duration(milliseconds: 220);
  static const refinementDuration = Duration(milliseconds: 60);
  static const estimatedSeekLayouts = 3;
}

/// Keeps the existing lazy/reorderable list and registers only mounted rows.
/// Estimates accelerate distant seeks; only measured geometry completes one.
class RevealableLayerList extends StatefulWidget {
  const RevealableLayerList({
    super.key,
    required this.sceneId,
    required this.ids,
    required this.intent,
    required this.visible,
    required this.itemBuilder,
    required this.onReorderItem,
  });
  final String sceneId;
  final List<String> ids;
  final LayerRevealIntent intent;
  final bool visible;
  final Widget Function(BuildContext, int, GlobalKey) itemBuilder;
  final void Function(int, int) onReorderItem;

  @override
  State<RevealableLayerList> createState() => _RevealableLayerListState();
}

class _RevealableLayerListState extends State<RevealableLayerList> {
  final _scroll = ScrollController();
  final _viewport = GlobalKey();
  final Map<String, _LayerRowState> _rows = {};
  int _sequence = 0, _handledRevision = -1;
  int? _activeSequence;
  bool _reordering = false, _scheduled = false;
  Object? _reorderToken, _mountedProxy;

  @override
  void initState() {
    super.initState();
    widget.intent.addListener(_changed);
    _changed();
  }

  @override
  void didUpdateWidget(RevealableLayerList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.intent != widget.intent) {
      oldWidget.intent.removeListener(_changed);
      widget.intent.addListener(_changed);
      _handledRevision = -1;
    }
    if (oldWidget.sceneId != widget.sceneId ||
        (!oldWidget.visible && widget.visible)) {
      _handledRevision = -1;
    }
    if (oldWidget.sceneId != widget.sceneId ||
        (oldWidget.visible && !widget.visible)) {
      _reordering = false;
      _reorderToken = null;
      _cancel();
    }
    _schedule();
  }

  void _cancel({bool stopAnimation = true}) {
    _sequence++;
    if (stopAnimation &&
        !_reordering &&
        _activeSequence != null &&
        _scroll.hasClients &&
        _scroll.position.isScrollingNotifier.value) {
      _scroll.jumpTo(_scroll.offset);
    }
  }

  void _changed() {
    if (widget.intent.gestureActive && _activeSequence != null) {
      _handledRevision = -1;
    }
    _cancel();
    _schedule();
  }

  void _schedule() {
    if (_scheduled ||
        !widget.visible ||
        _reordering ||
        widget.intent.gestureActive ||
        _handledRevision == widget.intent.revision ||
        widget.intent.target == null) {
      return;
    }
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (!mounted ||
          !widget.visible ||
          _reordering ||
          widget.intent.gestureActive ||
          _handledRevision == widget.intent.revision) {
        return;
      }
      final target = widget.intent.target;
      if (target == null ||
          target.sceneId != widget.sceneId ||
          !widget.ids.contains(target.graphicId)) {
        return;
      }
      _handledRevision = widget.intent.revision;
      if (target.source == LayerSelectionSource.layer) return;
      unawaited(_run(target.graphicId, ++_sequence));
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  bool _current(String id, int sequence) =>
      mounted &&
      sequence == _sequence &&
      widget.visible &&
      !_reordering &&
      !widget.intent.gestureActive &&
      widget.intent.target?.sceneId == widget.sceneId &&
      widget.intent.target?.graphicId == id &&
      widget.ids.contains(id) &&
      _scroll.hasClients;

  Rect? _rect(GlobalKey key) {
    final box = key.currentContext?.findRenderObject();
    final viewport = _viewport.currentContext?.findRenderObject();
    if (box is! RenderBox ||
        viewport is! RenderBox ||
        !box.hasSize ||
        !viewport.hasSize ||
        !box.attached) {
      return null;
    }
    RenderObject? ancestor = box;
    while (ancestor != null && ancestor != viewport) {
      final data = ancestor.parentData;
      // Focused input may be kept alive offscreen; its parked geometry is not
      // a reliable seek anchor. Reorder proxies are in a different viewport.
      if (data is SliverMultiBoxAdaptorParentData && data.keptAlive) {
        return null;
      }
      ancestor = ancestor.parent;
    }
    if (ancestor != viewport) return null;
    return box.localToGlobal(Offset.zero, ancestor: viewport) & box.size;
  }

  Future<void> _move(double offset, Duration duration, bool reduced) async {
    final p = _scroll.position;
    final destination = offset.clamp(p.minScrollExtent, p.maxScrollExtent);
    if ((destination - p.pixels).abs() < .5) return;
    if (reduced) {
      _scroll.jumpTo(destination);
    } else {
      await _scroll.animateTo(
        destination,
        duration: duration,
        curve: Curves.easeOutCubic,
      );
    }
    if (mounted) await WidgetsBinding.instance.endOfFrame;
  }

  Future<void> _run(String id, int sequence) async {
    _activeSequence = sequence;
    try {
      await _reveal(id, sequence);
    } finally {
      if (_activeSequence == sequence) _activeSequence = null;
    }
  }

  Future<void> _reveal(String id, int sequence) async {
    final reduced =
        MediaQuery.disableAnimationsOf(context) ||
        MediaQuery.accessibleNavigationOf(context);
    // After a few estimates, measured edge traversal makes strict index
    // progress. At most one pass per row remains; there is no fixed 32-pass
    // cutoff that can silently discard a valid distant target.
    for (
      var pass = 0;
      pass < widget.ids.length + LayerRevealPolicy.estimatedSeekLayouts + 2;
      pass++
    ) {
      if (!_current(id, sequence)) return;
      final viewport = _viewport.currentContext?.findRenderObject();
      if (viewport is! RenderBox || !viewport.hasSize) return;
      final height = viewport.size.height;
      final row = _rows[id];
      final anchor = row == null ? null : _rect(row.anchor);
      if (anchor != null) {
        // The measured header and timing fields are the useful editing entry.
        // A tall card never forces its entire expanded body into the viewport.
        final requiredBottom = anchor.top + math.min(anchor.height, height);
        final delta = anchor.top < 0
            ? anchor.top
            : requiredBottom > height
            ? requiredBottom - height
            : 0.0;
        if (delta.abs() < .5) return;
        await _move(
          _scroll.offset + delta,
          pass == 0
              ? LayerRevealPolicy.duration
              : LayerRevealPolicy.refinementDuration,
          reduced,
        );
        continue;
      }
      final index = widget.ids.indexOf(id);
      final mountedRows = <(int, Rect)>[];
      for (final entry in _rows.entries) {
        final rect = _rect(entry.value.bounds);
        final i = widget.ids.indexOf(entry.key);
        if (rect != null && i >= 0) mountedRows.add((i, rect));
      }
      if (mountedRows.isEmpty) return;
      mountedRows.sort((a, b) => a.$1.compareTo(b.$1));
      final first = mountedRows.first, last = mountedRows.last;
      final mean =
          mountedRows.fold<double>(0, (sum, row) => sum + row.$2.height) /
          mountedRows.length;
      // A measured estimate, not index * a fixed/prototype height. Re-layout
      // corrects estimates as selected cards expand and scroll extents change.
      final edge = index < first.$1 ? first : last;
      var delta = pass < LayerRevealPolicy.estimatedSeekLayouts
          ? edge.$2.top + (index - edge.$1) * mean
          : index < first.$1
          ? first.$2.top - height / 2
          : last.$2.bottom - height / 4;
      if (delta.abs() < .5) {
        delta = index < first.$1 ? -height : height;
      }
      final before = _scroll.offset;
      await _move(
        before + delta,
        pass == 0
            ? LayerRevealPolicy.duration
            : LayerRevealPolicy.refinementDuration,
        reduced,
      );
      if (!_current(id, sequence)) return;
      if ((_scroll.offset - before).abs() < .5) return;
    }
  }

  @override
  void dispose() {
    widget.intent.removeListener(_changed);
    _sequence++;
    _rows.clear();
    _scroll.dispose();
    super.dispose();
  }

  void _releaseReorder(Object? token) {
    if (!mounted || token == null || !identical(token, _reorderToken)) return;
    _reordering = false;
    _reorderToken = null;
    _mountedProxy = null;
    _schedule();
  }

  void _pointerEnded() {
    final token = _reorderToken;
    if (token == null) return;
    // Cancellation before the overlay's first build has no proxy to dispose.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!identical(_mountedProxy, token)) _releaseReorder(token);
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  Widget _proxy(Widget child, int index, Animation<double> animation) {
    final token = _reorderToken;
    return _DragProxyLifetime(
      key: ObjectKey(token),
      onMount: () => _mountedProxy = token,
      onDispose: () => _releaseReorder(token),
      child: TooltipVisibility(
        visible: false,
        child: AnimatedBuilder(
          animation: animation,
          builder: (context, child) => Material(
            elevation: 6 * Curves.easeInOut.transform(animation.value),
            child: child,
          ),
          child: child,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (_) => _cancel(),
    onPointerSignal: (_) => _cancel(),
    onPointerUp: (_) => _pointerEnded(),
    onPointerCancel: (_) => _pointerEnded(),
    child: NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification is ScrollStartNotification &&
                notification.dragDetails != null ||
            notification is UserScrollNotification &&
                notification.direction != ScrollDirection.idle) {
          _cancel(stopAnimation: false);
        }
        return false;
      },
      child: SizedBox(
        key: _viewport,
        child: ReorderableListView.builder(
          scrollController: _scroll,
          buildDefaultDragHandles: false,
          onReorderStart: (_) {
            if (_activeSequence != null) _handledRevision = -1;
            _cancel();
            _reordering = true;
            _reorderToken = Object();
            Tooltip.dismissAllToolTips();
          },
          // onReorderEnd fires before the drop animation ends, and is not
          // called on cancellation. The proxy lifetime owns this gate instead.
          proxyDecorator: _proxy,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          itemCount: widget.ids.length,
          onReorderItem: widget.onReorderItem,
          itemBuilder: (context, index) => _LayerRow(
            key: ValueKey(widget.ids[index]),
            id: widget.ids[index],
            owner: this,
            builder: (context, anchor) =>
                widget.itemBuilder(context, index, anchor),
          ),
        ),
      ),
    ),
  );
}

class _LayerRow extends StatefulWidget {
  const _LayerRow({
    super.key,
    required this.id,
    required this.owner,
    required this.builder,
  });
  final String id;
  final _RevealableLayerListState owner;
  final Widget Function(BuildContext, GlobalKey) builder;
  @override
  State<_LayerRow> createState() => _LayerRowState();
}

class _LayerRowState extends State<_LayerRow> {
  final bounds = GlobalKey(), anchor = GlobalKey();
  @override
  void initState() {
    super.initState();
    widget.owner._rows[widget.id] = this;
  }

  @override
  void dispose() {
    if (identical(widget.owner._rows[widget.id], this)) {
      widget.owner._rows.remove(widget.id);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      SizedBox(key: bounds, child: widget.builder(context, anchor));
}

class _DragProxyLifetime extends StatefulWidget {
  const _DragProxyLifetime({
    super.key,
    required this.onMount,
    required this.onDispose,
    required this.child,
  });
  final VoidCallback onMount, onDispose;
  final Widget child;
  @override
  State<_DragProxyLifetime> createState() => _DragProxyLifetimeState();
}

class _DragProxyLifetimeState extends State<_DragProxyLifetime> {
  @override
  void initState() {
    super.initState();
    widget.onMount();
  }

  @override
  void dispose() {
    widget.onDispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
