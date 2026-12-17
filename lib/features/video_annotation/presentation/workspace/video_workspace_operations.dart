part of 'video_workspace_page.dart';

enum _WorkspaceOperation {
  tracking,
  editingAudio,
  exporting,
  insertingLibrary,
  copying,
  editingDrawing,
}

mixin _WorkspaceOperations on State<VideoWorkspacePage> {
  @override
  void initState() {
    super.initState();
    _attachNativeCommands();
  }

  void _attachNativeCommands() {
    final previous = _nativeCommands;
    if (previous != null) unawaited(previous.close());
    _nativeCommands = null;
    final register = widget.registerNativeCommands;
    if (register != null) {
      _nativeCommands = VideoNativeCommands(
        registration: register(),
        importer: widget.importer,
        files: widget.files,
        busy: () => _operationActive,
        onSettings: () => _withSession(drawingSettings),
        onClose: () {
          if (mounted) Navigator.of(context).maybePop();
        },
        onExport: widget.exporter == null ? null : () => _withSession(export),
      );
    }
  }

  @override
  void didUpdateWidget(covariant VideoWorkspacePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.importer != widget.importer ||
        oldWidget.files != widget.files ||
        oldWidget.exporter != widget.exporter ||
        oldWidget.registerNativeCommands != widget.registerNativeCommands) {
      _attachNativeCommands();
    }
  }

  @override
  void dispose() {
    final commands = _nativeCommands;
    if (commands != null) unawaited(commands.close());
    super.dispose();
  }

  void _withSession(ValueChanged<VideoWorkspaceSession> action) {
    if (!mounted) return;
    final session = widget.importer.state.workspace;
    if (session != null) action(session);
  }

  VideoNativeCommands? _nativeCommands;
  VideoPortableCopyCubit? _portableCopyOwner;
  final _active = <_WorkspaceOperation>{};
  bool get _operationActive => _active.isNotEmpty;
  bool get tracking => _active.contains(_WorkspaceOperation.tracking);
  bool get editingAudio => _active.contains(_WorkspaceOperation.editingAudio);
  bool get exporting => _active.contains(_WorkspaceOperation.exporting);
  bool get insertingLibrary =>
      _active.contains(_WorkspaceOperation.insertingLibrary);
  bool get copying => _active.contains(_WorkspaceOperation.copying);
  bool get editingDrawing =>
      _active.contains(_WorkspaceOperation.editingDrawing);

  Future<void> _run(
    _WorkspaceOperation operation,
    Future<void> Function() action,
  ) async {
    if (!mounted || _active.contains(operation)) return;
    setState(() => _active.add(operation));
    _nativeCommands?.refresh();
    try {
      await action();
    } finally {
      if (mounted) setState(() => _active.remove(operation));
      _nativeCommands?.refresh();
    }
  }

  bool _blocksExit() =>
      tracking ||
      editingAudio ||
      insertingLibrary ||
      editingDrawing ||
      (_portableCopyOwner?.state.busy ?? false) ||
      (widget.exporter?.state.busy ?? false);
}
