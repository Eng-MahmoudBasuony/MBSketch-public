import 'package:flutter/material.dart';

import '../../../../l10n/app_strings.dart';
import '../../../design_system/presentation/typography/app_text.dart';

class ReviewTravel extends StatelessWidget {
  const ReviewTravel({super.key, required this.info});
  final Map<String, dynamic> info;

  @override
  Widget build(BuildContext context) {
    String distance(String key) => (info[key] as num).toStringAsFixed(2);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppText(context.l10n.mcpTravel),
        Directionality(
          textDirection: TextDirection.ltr,
          child: AppText(
            '${distance("beforeTravel")} → ${distance("afterTravel")}',
          ),
        ),
        AppText(context.l10n.mcpRoute),
        Directionality(
          textDirection: TextDirection.ltr,
          child: AppText(
            (info['order'] as List).join(' · '),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
