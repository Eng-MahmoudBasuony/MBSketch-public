import 'package:flutter/material.dart';

import '../../../domain/platform_export_projection.dart';
import '../../../domain/export_delivery.dart';
import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/typography/app_text.dart';

class CompositionRow extends StatelessWidget {
  const CompositionRow({
    super.key,
    required this.choice,
    required this.onChoose,
    required this.onPrepare,
  });
  final ExportCompositionChoice choice;
  OutputBinding get binding => choice.binding;
  final ValueChanged<String> onChoose;
  final VoidCallback? onPrepare;
  @override
  Widget build(BuildContext context) {
    final d = binding.destination;
    final versions = choice.versions;
    final sameAspect = choice.canUseOriginal;
    final hasChoice = choice.hasChoice;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppText(
              '${d.width} × ${d.height}',
              textDirection: TextDirection.ltr,
            ),
            if (!hasChoice && binding.original)
              AppText(context.l10n.originalComposition)
            else if (!hasChoice && binding.variant != null)
              AppText(binding.variant!.name),
            AppText(
              binding.ready ? context.l10n.ready : context.l10n.needsUpdating,
            ),
            if (hasChoice)
              DropdownButton<String>(
                isExpanded: true,
                value: binding.original ? '' : binding.variant?.id,
                items: [
                  if (sameAspect)
                    DropdownMenuItem(
                      value: '',
                      child: AppText(context.l10n.originalComposition),
                    ),
                  for (final v in versions)
                    DropdownMenuItem(
                      value: v.id,
                      child: AppText(v.name, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (id) {
                  if (id != null) onChoose(id);
                },
              ),
            AppButton.textIcon(
              onPressed: onPrepare,
              icon: Icon(
                binding.ready ? Icons.preview_outlined : Icons.auto_awesome,
              ),
              label: AppText(
                binding.ready
                    ? context.l10n.reviewUpdateOutput
                    : context.l10n.prepareApproveComposition,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
