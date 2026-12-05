import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../buttons/app_button.dart';
import '../../typography/app_text.dart';

class SettingsWorkspaceActions extends StatelessWidget {
  const SettingsWorkspaceActions({
    super.key,
    required this.onClose,
    required this.onSave,
    required this.onReset,
  });
  final VoidCallback onClose, onSave, onReset;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final labelSize = Theme.of(context).textTheme.labelLarge?.fontSize ?? 14;
      final textScale = math.max(
        1.0,
        MediaQuery.textScalerOf(context).scale(labelSize) / labelSize,
      );
      final compact = box.maxWidth < 520 * textScale;
      final buttons = <Widget>[
        AppButton.primary(
          onPressed: onSave,
          style: FilledButton.styleFrom(
            minimumSize: Size(compact ? 136 : 175, 44),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(9),
            ),
          ),
          child: AppText(context.l10n.saveChanges),
        ),
        const SizedBox(width: 12),
        AppButton.secondary(
          onPressed: onClose,
          style: OutlinedButton.styleFrom(
            minimumSize: Size(compact ? 88 : 120, 44),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(9),
            ),
          ),
          child: AppText(context.l10n.cancel),
        ),
      ];
      final reset = AppButton.text(
        onPressed: onReset,
        child: AppText(context.l10n.restoreDefaults),
      );
      return compact
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                OverflowBar(
                  spacing: 12,
                  overflowSpacing: 8,
                  alignment: MainAxisAlignment.start,
                  overflowAlignment: OverflowBarAlignment.start,
                  children: [buttons[0], buttons[2]],
                ),
                Align(alignment: AlignmentDirectional.centerEnd, child: reset),
              ],
            )
          : Row(children: [...buttons, const Spacer(), reset]);
    },
  );
}
