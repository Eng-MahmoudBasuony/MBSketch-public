import 'package:flutter/material.dart';

/// Bound chrome independently so enlarged text keeps the body bounded and
/// leaves all header/action content reachable by scrolling.
class SettingsWorkspaceChrome extends StatefulWidget {
  const SettingsWorkspaceChrome({
    super.key,
    required this.maxHeight,
    required this.child,
  });
  final double maxHeight;
  final Widget child;
  @override
  State<SettingsWorkspaceChrome> createState() => _WorkspaceChromeState();
}

class _WorkspaceChromeState extends State<SettingsWorkspaceChrome> {
  final _scroll = ScrollController();
  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(maxHeight: widget.maxHeight),
    child: Scrollbar(
      controller: _scroll,
      thumbVisibility: true,
      child: ScrollConfiguration(
        behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
        child: SingleChildScrollView(
          controller: _scroll,
          primary: false,
          child: widget.child,
        ),
      ),
    ),
  );
}
