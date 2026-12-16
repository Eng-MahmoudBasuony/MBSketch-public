import 'package:flutter/material.dart';

import '../../../../design_system/presentation/layout/touch_target_scope.dart';

/// Keep the tracks interactive even when controls wrap onto several lines.
class TimelinePanelLayout extends StatelessWidget {
  const TimelinePanelLayout({
    super.key,
    required this.controls,
    required this.tracks,
  });
  final Widget controls;
  final Widget tracks;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      // Reserve space for the ruler and a track, scaling down on short panels.
      const trackHeight = 80.0;
      const dividerHeight = 1.0;
      final reserved = (box.maxHeight / 3).clamp(
        0.0,
        trackHeight + dividerHeight,
      );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: box.maxHeight - reserved),
            child: SingleChildScrollView(
              primary: false,
              child: TouchTargetScope(child: controls),
            ),
          ),
          const Divider(height: dividerHeight),
          Expanded(child: tracks),
        ],
      );
    },
  );
}
