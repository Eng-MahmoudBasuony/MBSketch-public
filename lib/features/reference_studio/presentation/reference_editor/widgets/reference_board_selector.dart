import 'package:flutter/material.dart';

import '../../../../design_system/presentation/typography/app_text.dart';
import '../../../domain/reference_document.dart';

class ReferenceBoardSelector extends StatelessWidget {
  const ReferenceBoardSelector({
    super.key,
    required this.boards,
    required this.selectedId,
    required this.busy,
    required this.onSelected,
  });
  final List<ReferenceBoard> boards;
  final String? selectedId;
  final bool busy;
  final ValueChanged<String> onSelected;
  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      children: [
        for (final (index, b) in boards.indexed)
          ChoiceChip(
            avatar: Icon(
              b.approved
                  ? Icons.check_circle
                  : b.candidate != null
                  ? Icons.preview
                  : Icons.image_outlined,
              size: 18,
            ),
            label: AppText('${index + 1}. ${b.title}'),
            selected: selectedId == b.id,
            onSelected: busy ? null : (_) => onSelected(b.id),
          ),
      ],
    );
  }
}
