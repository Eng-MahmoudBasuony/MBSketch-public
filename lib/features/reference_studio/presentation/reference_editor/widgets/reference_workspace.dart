import 'package:flutter/material.dart';

import '../../../../design_system/presentation/feedback/app_progress_indicator.dart';

/// Keep the script usable when feedback, translated actions, or the keyboard
/// take up most of the available height. At full size the footer hugs its content.
class ReferenceWorkspace extends StatelessWidget {
  const ReferenceWorkspace({
    super.key,
    required this.busy,
    required this.content,
    required this.footer,
    this.feedback,
  });

  final bool busy;
  final Widget content, footer;
  final Widget? feedback;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      if (busy) const AppLinearProgressIndicator(),
      Expanded(
        child: LayoutBuilder(
          builder: (context, box) => Column(
            children: [
              Expanded(child: content),
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: box.maxHeight * .6),
                child: SingleChildScrollView(
                  primary: false,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [?feedback, footer],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ],
  );
}
