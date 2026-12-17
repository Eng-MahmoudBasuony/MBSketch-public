import 'dart:async';

import 'package:flutter/material.dart';

import '../../../l10n/app_strings.dart';
import '../../design_system/presentation/buttons/app_button.dart';
import '../../design_system/presentation/typography/app_text.dart';
import '../domain/editor_edits.dart';
import '../../design_system/presentation/dialogs/app_dialog.dart';
import 'connection_setup.dart';
import 'widgets/review_frame.dart';

void showEditReview(
  NavigatorState navigator,
  EditorEdits request,
  String client,
) {
  final id = request.proposalId;
  if (!navigator.mounted) {
    request.decide(id, false);
    return;
  }
  final info = request.status(id);
  final drawing = info.containsKey('operation');
  final hand = info['operation'] == 'set_hand_style';
  final frames = request.preview;
  if (frames == null) return;
  final label = request.label;
  final route = DialogRoute<bool>(
    context: navigator.context,
    barrierDismissible: false,
    builder: (context) {
      final s = context.l10n;
      final colors = Theme.of(context).colorScheme;
      String seconds(String key) => (info[key] as num).toStringAsFixed(2);
      return AppDialog.alert(
        title: AppText(
          hand
              ? s.mcpHandReview
              : drawing
              ? s.mcpInkReview
              : s.mcpReview,
        ),
        scrollable: true,
        content: SizedBox(
          width: 620,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              AppText(
                '$client · ${s.scene} ${info["sceneNumber"]} · $label',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 14),
              AppText(
                '${s.mcpPreviewTime} ${frames.seconds.toStringAsFixed(2)}',
              ),
              const SizedBox(height: 6),
              Row(
                textDirection: TextDirection.ltr,
                children: [
                  Expanded(
                    child: ReviewFrame(
                      png: frames.before.png,
                      label: s.mcpBefore,
                      seconds: drawing ? null : seconds('beforeSeconds'),
                    ),
                  ),
                  Expanded(
                    child: ReviewFrame(
                      png: frames.after.png,
                      label: s.mcpAfter,
                      seconds: drawing ? null : seconds('afterSeconds'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (info.containsKey('beforeInk'))
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: AppText('${info["beforeInk"]} → ${info["afterInk"]}'),
                ),
              if (info.containsKey('order')) ...[
                AppText(s.mcpTravel),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: AppText(
                    '${seconds("beforeTravel")} → ${seconds("afterTravel")}',
                  ),
                ),
                AppText(s.mcpRoute),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: AppText(
                    (info['order'] as List).join(' · '),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
              if (!drawing) ...[
                AppText(s.mcpTiming),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: AppText(
                    '${seconds("projectBeforeSeconds")} → ${seconds("projectAfterSeconds")}',
                  ),
                ),
              ],
              const SizedBox(height: 12),
              AppText(
                hand
                    ? s.mcpHandHint
                    : drawing
                    ? s.mcpStrokeHint
                    : s.mcpReviewHint,
                style: TextStyle(color: colors.onSurfaceVariant),
              ),
            ],
          ),
        ),
        actions: [
          AppButton.text(
            onPressed: () => Navigator.pop(context, false),
            child: AppText(s.discard),
          ),
          AppButton.primary(
            onPressed: () => Navigator.pop(context, true),
            style: connectionButtonStyle(context),
            child: AppText(s.apply),
          ),
        ],
      );
    },
  );
  final sub = request.finished.listen((_) {
    if (route.isActive && navigator.mounted) navigator.removeRoute(route);
  });
  unawaited(
    navigator.push(route).then((apply) {
      unawaited(sub.cancel());
      request.decide(id, apply == true);
    }),
  );
}
