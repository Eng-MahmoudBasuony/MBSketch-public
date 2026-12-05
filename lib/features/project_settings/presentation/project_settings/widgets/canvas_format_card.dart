import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../domain/project_settings_draft.dart';
import '../../../../design_system/presentation/typography/app_text.dart';

class CanvasFormatCard extends StatelessWidget {
  const CanvasFormatCard({
    super.key,
    required this.format,
    required this.selected,
    required this.onTap,
  });
  final CanvasFormat format;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), colors = theme.colorScheme;
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: colors.surface,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            height: 110,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: selected ? colors.primary : colors.outlineVariant,
                width: selected ? 1.5 : 1,
              ),
            ),
            child: Stack(
              children: [
                if (selected)
                  PositionedDirectional(
                    top: 9,
                    end: 9,
                    child: Icon(
                      Icons.check_circle,
                      size: 18,
                      color: colors.primary,
                    ),
                  ),
                Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        height: 34,
                        width: 52,
                        child: Center(
                          child: AspectRatio(
                            aspectRatio: format.aspectRatio,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                border: Border.all(
                                  color: colors.onSurface,
                                  width: 2,
                                ),
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      AppText(
                        context.localizeMessage(format.label),
                        style: theme.textTheme.bodyMedium,
                      ),
                      AppText(
                        format.ratio,
                        textDirection: TextDirection.ltr,
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
