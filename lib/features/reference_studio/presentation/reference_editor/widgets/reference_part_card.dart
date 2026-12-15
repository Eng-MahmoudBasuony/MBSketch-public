import 'package:flutter/material.dart';

import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/buttons/app_icon_button.dart';
import '../../../../../l10n/app_strings.dart';
import '../../../../design_profiles/presentation/profiles/widgets/profile_generation_session_panel.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import '../../../domain/sessions/reference_cubit.dart';
import '../../../domain/reference_document.dart';
import '../../cutout_editor/reference_cutout_dialog.dart';
import 'reference_encoded_image.dart';
import 'reference_svg_preview.dart';

class ReferencePartCard extends StatelessWidget {
  const ReferencePartCard({
    super.key,
    required this.part,
    required this.board,
    required this.cubit,
    required this.technicalRevision,
    required this.busy,
    required this.showPreview,
    required this.onTogglePreview,
    required this.ask,
  });
  final ReferencePart part;
  final ReferenceBoard board;
  final ReferenceCubit cubit;
  final bool technicalRevision;
  final bool busy;
  final bool showPreview;
  final VoidCallback onTogglePreview;
  final Future<String?> Function(String) ask;
  Future<void> _isolate(BuildContext context) async {
    final source = await cubit.cutoutSource(board.id, part.id);
    if (!context.mounted) {
      return;
    }
    final contours = await showDialog<List<List<Offset>>>(
      context: context,
      builder: (_) => ReferenceCutoutDialog(
        source: source,
        initial: part.contours,
        name: part.name,
      ),
    );
    if (contours != null && context.mounted) {
      await cubit.setCutout(board.id, part.id, contours);
    }
  }

  Future<void> _revise(BuildContext context) async {
    final text = await ask(
      technicalRevision
          ? context.l10n.describeSceneRevision
          : context.l10n.describeImageRevision,
    );
    if (text != null && context.mounted) {
      await cubit.revisePart(board.id, part.id, text);
    }
  }

  Future<void> _restart(BuildContext context) async {
    final text = await ask(context.l10n.describeImageRevision);
    if (text != null && text.trim().isNotEmpty && context.mounted) {
      await cubit.restartPartGeneration(board.id, part.id, text);
    }
  }

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(10),
      child: Column(
        children: [
          ListTile(
            title: AppText(part.name),
            trailing: Wrap(
              children: [
                AppIconButton(
                  tooltip: context.l10n.isolateElement,
                  icon: const Icon(Icons.content_cut),
                  onPressed: busy || part.candidate != null
                      ? null
                      : () => _isolate(context),
                ),
                AppIconButton(
                  tooltip: context.l10n.reviseSelectedElement,
                  onPressed: busy ? null : () => _revise(context),
                  icon: const Icon(Icons.edit_outlined),
                ),
                AppIconButton(
                  tooltip: context.l10n.removeRegion,
                  onPressed: busy
                      ? null
                      : () => cubit.removeRegion(board.id, part.id),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
          if (part.svg == null)
            AppText(context.l10n.convertsAutomaticallySvgWhenAdded),
          if (part.svgCandidate != null || part.svg != null) ...[
            AppButton.textIcon(
              onPressed: onTogglePreview,
              icon: const Icon(Icons.preview),
              label: AppText(context.l10n.reviewSvgDetail),
            ),
            if (showPreview)
              SizedBox(
                height: 240,
                child: ReferenceSvgPreview(
                  svg: (part.svgCandidate ?? part.svg)!,
                ),
              ),
            AppText(
              (part.svgCandidate != null
                  ? context.l10n.vectorPreviewNotYetApproved
                  : context.l10n.approvedSvgElement),
            ),
            if (part.svgCandidate != null)
              AppButton.primary(
                onPressed: busy
                    ? null
                    : () => cubit.acceptSvg(board.id, part.id),
                child: AppText(context.l10n.approveSvgElement),
              ),
          ],
          if (cubit.hasPendingPartGeneration(board.id, part.id))
            ProfileGenerationSessionPanel(
              session: cubit.partGeneration(board.id, part.id)!,
              onResume:
                  busy || !cubit.canResumePartGeneration(board.id, part.id)
                  ? null
                  : () => cubit.resumePartGeneration(board.id, part.id),
              onRestart: busy ? null : () => _restart(context),
            ),
          if (part.candidate != null) ...[
            SizedBox(
              height: 180,
              child: ReferenceEncodedImage(data: part.candidate!),
            ),
            AppButton.primary(
              onPressed: busy
                  ? null
                  : () => cubit.acceptPart(board.id, part.id),
              child: AppText(context.l10n.approveElementRevision),
            ),
          ],
        ],
      ),
    ),
  );
}
