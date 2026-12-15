import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import '../../../domain/reference_document.dart';
import '../../../domain/sessions/reference_cubit.dart';
import 'reference_board_canvas.dart';

class ReferenceBoardPreview extends StatelessWidget {
  const ReferenceBoardPreview({
    super.key,
    required this.board,
    required this.cubit,
    required this.selecting,
    required this.advanced,
    required this.start,
    required this.end,
    required this.onSelectionStart,
    required this.onSelectionUpdate,
    required this.onSelectionEnd,
    required this.onToggleSelection,
  });
  final ReferenceBoard board;
  final ReferenceCubit cubit;
  final bool selecting;
  final bool advanced;
  final Offset? start;
  final Offset? end;
  final ValueChanged<Offset> onSelectionStart;
  final ValueChanged<Offset> onSelectionUpdate;
  final VoidCallback onSelectionEnd;
  final VoidCallback onToggleSelection;
  @override
  Widget build(BuildContext context) {
    final data = board.candidate ?? board.image;
    if (data == null) return const SizedBox.shrink();
    return Column(
      children: [
        if (board.candidate != null)
          AppText(context.l10n.candidatePreviewApprovedArtworkUnchanged),
        if (board.independentCandidate || board.independentAnimation)
          AppText(
            context
                .l10n
                .connectionsAddedAsSeparateEditableElementsWhenPreparingScene,
          ),
        ReferenceBoardCanvas(
          board: board,
          selecting: selecting,
          advanced: advanced,
          start: start,
          end: end,

          onSelectionStart: onSelectionStart,
          onSelectionUpdate: onSelectionUpdate,
          onSelectionEnd: onSelectionEnd,
        ),
        if (board.candidate != null)
          AppButton.primaryIcon(
            onPressed: cubit.state.busy ? null : () => cubit.approve(board.id),
            icon: const Icon(Icons.check),
            label: AppText(
              (board.editableCandidate != null
                  ? context.l10n.approveTechnicalScene
                  : context.l10n.approveImage),
            ),
          ),
        if (board.editableCandidate != null || board.editableScene != null)
          AppText(context.l10n.technicalSceneCodeElementsRemainEditable),
        if (advanced &&
            board.approved &&
            board.candidate == null &&
            board.editableScene == null) ...[
          AppText(
            context
                .l10n
                .approvedImagesConvertAutomaticallySvgWhenAddedReadyPenDrawingRegionsEach,
          ),
          if (board.parts.any((p) => p.svg != null))
            AppButton.secondaryIcon(
              onPressed: cubit.state.busy
                  ? null
                  : () => cubit.exportSvgElements(board.id),
              icon: const Icon(Icons.folder_zip_outlined),
              label: AppText(context.l10n.exportApprovedSvgElements),
            ),
          Wrap(
            spacing: 12,
            children: [
              if (board.parts.isEmpty)
                AppButton.secondaryIcon(
                  onPressed: cubit.state.busy
                      ? null
                      : () => cubit.suggestRegions(board.id),
                  icon: const Icon(Icons.auto_awesome_mosaic),
                  label: AppText(context.l10n.suggestDetailedElementRegions),
                ),
              if (board.parts.isNotEmpty)
                AppButton.secondaryIcon(
                  onPressed: cubit.state.busy
                      ? null
                      : () => cubit.traceRegions(board.id),
                  icon: const Icon(Icons.polyline),
                  label: AppText(context.l10n.convertRegionsDetailedSvgLocally),
                ),
            ],
          ),
          AppText(
            context
                .l10n
                .addingConvertsApprovedImagesSvgLocallyNewConversionsRemoveNearWhiteExterior,
          ),
          AppButton.secondaryIcon(
            onPressed: cubit.state.busy ? null : onToggleSelection,
            icon: const Icon(Icons.crop),
            label: AppText(
              (selecting
                  ? context.l10n.dragOverRegionImage
                  : context.l10n.selectAnimationRegions),
            ),
          ),
        ],
      ],
    );
  }
}
