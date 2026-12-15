import 'package:flutter/material.dart';

import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/fields/app_text_field.dart';
import '../../../../../l10n/app_strings.dart';
import '../../../../design_profiles/presentation/profiles/widgets/profile_generation_session_panel.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import '../../../domain/sessions/reference_cubit.dart';
import '../../../domain/reference_document.dart';

class ReferenceBoardGeneration extends StatelessWidget {
  const ReferenceBoardGeneration({
    super.key,
    required this.board,
    required this.cubit,
    required this.busy,
    required this.technicalRevision,
    required this.revision,
  });
  final ReferenceBoard board;
  final ReferenceCubit cubit;
  final bool busy;
  final bool technicalRevision;
  final TextEditingController revision;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final label = switch ((technicalRevision, board.image == null)) {
      (true, true) => l10n.generateSceneReference,
      (true, false) => l10n.proposeSceneRevision,
      (false, true) => l10n.generateImageReference,
      (false, false) => l10n.proposeImageRevision,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppTextField(
          controller: revision,
          enabled: !busy,
          maxLength: 1000,
          decoration: InputDecoration(
            labelText: technicalRevision
                ? context.l10n.describeSceneRevision
                : context.l10n.describeImageRevision,
          ),
        ),
        if (cubit.hasPendingBoardGeneration(board.id))
          ProfileGenerationSessionPanel(
            session: cubit.boardGeneration(board.id)!,
            onResume: busy || !cubit.canResumeBoardGeneration(board.id)
                ? null
                : () => cubit.resumeGeneration(board.id),
            onRestart: busy
                ? null
                : () => cubit.restartGeneration(board.id, revision.text),
          )
        else
          AppButton.primaryIcon(
            onPressed: busy
                ? null
                : () => cubit.generate(board.id, revision.text),
            icon: const Icon(Icons.auto_awesome),
            label: AppText(label),
          ),
      ],
    );
  }
}
