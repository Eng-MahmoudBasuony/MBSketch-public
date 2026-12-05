import 'package:flutter/material.dart';

import '../../../../../core/document/domain/export_destination.dart';
import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/images/app_image.dart';
import '../../../../design_system/presentation/typography/app_text.dart';

class DestinationCard extends StatelessWidget {
  const DestinationCard({
    super.key,
    required this.destination,
    required this.selected,
    required this.onTap,
  });
  final ExportDestination destination;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected
            ? colors.primaryContainer.withValues(alpha: .35)
            : colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: selected ? colors.primary : colors.outlineVariant,
            width: selected ? 2 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                AppImage.svgAsset(
                  'assets/platforms/${destination.brand}.svg',
                  width: 30,
                  height: 30,
                  excludeFromSemantics: true,
                  colorFilter: ColorFilter.mode(
                    colors.onSurface,
                    BlendMode.srcIn,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppText(context.localizeMessage(destination.title)),
                      if (destination.maxSeconds != null)
                        AppText(
                          context.l10n.upMinutes(
                            (destination.maxSeconds! / 60).round(),
                          ),
                        ),
                      AppText.caption(
                        '${destination.width} × ${destination.height}',
                        textDirection: TextDirection.ltr,
                      ),
                    ],
                  ),
                ),
                Icon(
                  selected ? Icons.check_box : Icons.check_box_outline_blank,
                  color: selected ? colors.primary : colors.outline,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
