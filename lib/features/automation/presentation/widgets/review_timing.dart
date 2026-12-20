import 'package:flutter/material.dart';

import '../../../../l10n/app_strings.dart';
import '../../../design_system/presentation/typography/app_text.dart';

class ReviewTiming extends StatelessWidget {
  const ReviewTiming({super.key, required this.info});
  final Map<String, dynamic> info;
  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    String seconds(String key) => (info[key] as num).toStringAsFixed(2);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (info['partCount'] case final int count)
          AppText('${s.layers} · $count'),
        if (info.containsKey('spokenSeconds'))
          AppText('${s.voiceover} · ${info["clipCount"]}'),
        if (info['matches'] case final List matches)
          AppText(
            '${s.synchronizeSceneNarration} · ${matches.length} / ${matches.length + (info["unmatchedCount"] as int)}',
          ),
        if (info['movedLayers'] case final int moved)
          AppText(
            '${s.drawingOrder} · $moved / ${info["graphicCount"]} ${s.layers}',
          ),
        AppText(s.mcpTiming),
        Directionality(
          textDirection: TextDirection.ltr,
          child: AppText(
            '${seconds("projectBeforeSeconds")} → ${seconds("projectAfterSeconds")}',
          ),
        ),
      ],
    );
  }
}
