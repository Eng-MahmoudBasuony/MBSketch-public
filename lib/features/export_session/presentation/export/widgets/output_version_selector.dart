import 'package:flutter/material.dart';

import '../../../../../core/document/domain/project.dart';
import '../../../../../core/document/domain/output_variant.dart';
import '../../../../output_variants/domain/output_composition.dart';
import '../../../../../l10n/app_strings.dart';

/// Displays output choices; document history and preparation remain with callers.
class OutputVersionSelector extends StatelessWidget {
  const OutputVersionSelector({
    super.key,
    required this.project,
    required this.output,
    required this.batch,
    required this.batchIds,
    required this.onSelect,
    required this.onRemove,
    required this.onBatch,
    required this.onBatchItem,
    required this.onPrepare,
  });
  final DoodleProject project;
  final OutputVariant? output;
  final bool batch;
  final Set<String> batchIds;
  final ValueChanged<String?> onSelect;
  final VoidCallback onRemove, onPrepare;
  final ValueChanged<bool> onBatch;
  final void Function(String, bool) onBatchItem;
  @override
  Widget build(BuildContext ctx) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      DropdownButtonFormField<String>(
        isExpanded: true,
        key: ValueKey(output?.id ?? ''),
        initialValue: output?.id ?? '',
        decoration: InputDecoration(labelText: ctx.l10n.outputVersion),
        items: [
          DropdownMenuItem(
            value: '',
            child: Text(ctx.l10n.originalComposition),
          ),
          for (final v in project.outputVariants)
            DropdownMenuItem(
              value: v.id,
              child: Text(
                '${v.name} · ${(v.sourceRevision == outputRevision(project) ? ctx.l10n.ready : ctx.l10n.needsUpdating)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
        onChanged: onSelect,
      ),
      if (output != null)
        TextButton.icon(
          icon: const Icon(Icons.delete_outline),
          label: const LText(AppString.removeOutputVersion),
          onPressed: onRemove,
        ),
      CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        title: const LText(AppString.exportMultipleVersions),
        value: batch,
        onChanged: (v) => onBatch(v ?? false),
      ),
      if (batch)
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            FilterChip(
              label: const LText(AppString.original),
              selected: batchIds.contains(''),
              onSelected: (v) => onBatchItem('', v),
            ),
            for (final v in project.outputVariants.where(
              (v) => v.sourceRevision == outputRevision(project),
            ))
              FilterChip(
                label: Text(v.name),
                selected: batchIds.contains(v.id),
                onSelected: (selected) => onBatchItem(v.id, selected),
              ),
          ],
        ),
      Align(
        alignment: AlignmentDirectional.centerEnd,
        child: TextButton.icon(
          icon: const Icon(Icons.auto_awesome),
          label: LText(
            output == null
                ? AppString.prepareAnotherSize
                : AppString.reviewUpdateOutput,
          ),
          onPressed: onPrepare,
        ),
      ),
    ],
  );
}
