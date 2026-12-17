part of '../bindings/workspace_view.dart';

class _WorkspaceCommandMenu extends StatelessWidget {
  const _WorkspaceCommandMenu({
    required this.window,
    required this.commands,
    required this.state,
    required this.child,
  });
  final EditorSession window;
  final EditorCommands commands;
  final EditorState state;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    // Draft choices update native command availability without rebuilding the
    // cached document presentation or moving its focus attachments.
    return BlocBuilder<DrawingOrderCubit, DrawingOrderState>(
      bloc: window.drawingOrder,
      builder: (_, _) {
        final primary = commands.nativeCommands(state);
        return BlocBuilder<NativeCommandScopeCubit, NativeCommandScopeState>(
          bloc: window.nativeCommandScope,
          builder: (_, scope) => NativeAppMenu(
            commands: scope.active
                ? {
                    ...scope.commands,
                    'About MBSketch': primary['About MBSketch'],
                    'What’s New': primary['What’s New'],
                  }
                : primary,
            commandScopeActive: scope.active ? true : null,
            child: child,
          ),
        );
      },
    );
  }
}
