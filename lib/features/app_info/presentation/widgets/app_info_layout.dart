import 'package:flutter/material.dart';

import '../../../design_system/presentation/typography/app_text.dart';

/// Shared About/history geometry; each screen supplies its own content/title.
class AppInfoLayout extends StatelessWidget {
  const AppInfoLayout({super.key, required this.title, required this.slivers});
  final String title;
  final List<Widget> slivers;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: AppText(title)),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 860),
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.all(24),
              sliver: SliverMainAxisGroup(slivers: slivers),
            ),
          ],
        ),
      ),
    ),
  );
}
