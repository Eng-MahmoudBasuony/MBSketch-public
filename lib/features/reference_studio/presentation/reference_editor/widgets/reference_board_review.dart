import 'package:flutter/material.dart';

import '../../../../design_system/presentation/typography/app_text.dart';
import '../../../domain/reference_document.dart';
import '../../../domain/sessions/reference_cubit.dart';
import 'reference_board_generation.dart';
import 'reference_part_card.dart';
import 'reference_prompt.dart';
import 'reference_region_editor.dart';

class ReferenceBoardReview extends StatelessWidget {
  const ReferenceBoardReview({
    super.key,
    required this.board,
    required this.previewPart,
    required this.onTogglePreview,
    required this.cubit,
    required this.state,
    required this.revision,
    required this.advanced,
  });
  final ReferenceBoard board;
  final ReferenceCubit cubit;
  final ReferenceState state;
  final TextEditingController revision;
  final bool advanced;
  final String? previewPart;
  final ValueChanged<String> onTogglePreview;

  @override
  Widget build(BuildContext context) {
    final technicalRevision =
        state.document.technicalStyle &&
        (board.editableScene != null || board.image == null);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 14),
        AppText(board.prompt),
        const SizedBox(height: 12),
        ReferenceRegionEditor(board: board, cubit: cubit, advanced: advanced),
        if (board.parts.isEmpty)
          ReferenceBoardGeneration(
            board: board,
            cubit: cubit,
            busy: state.busy,
            technicalRevision: technicalRevision,
            revision: revision,
          ),
        if (advanced)
          for (final part in board.parts)
            ReferencePartCard(
              part: part,
              board: board,
              cubit: cubit,
              technicalRevision: technicalRevision,
              busy: state.busy,
              showPreview: previewPart == part.id,
              onTogglePreview: () => onTogglePreview(part.id),
              ask: (title) => showReferencePrompt(context, title),
            ),
      ],
    );
  }
}
