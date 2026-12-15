part of 'revealable_layer_list.dart';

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
