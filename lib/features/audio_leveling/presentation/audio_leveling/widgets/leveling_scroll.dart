import 'package:flutter/material.dart';

class LevelingScroll extends StatefulWidget {
  const LevelingScroll({super.key, required this.children, this.trailing});
  final List<Widget> children;
  // Configuration/footer must stay mounted even outside the viewport.
  final Widget? trailing;
  @override
  State<LevelingScroll> createState() => _LevelingScrollState();
}

class _LevelingScrollState extends State<LevelingScroll> {
  final controller = ScrollController();
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scrollbar(
    controller: controller,
    child: CustomScrollView(
      controller: controller,
      primary: false,
      slivers: [
        SliverList.list(children: widget.children),
        if (widget.trailing != null) SliverToBoxAdapter(child: widget.trailing),
      ],
    ),
  );
}
