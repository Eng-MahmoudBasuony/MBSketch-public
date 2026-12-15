part of '../director_dialog.dart';

class _DirectorReferenceChips extends StatelessWidget {
  const _DirectorReferenceChips(this.state, this.onRemove);
  final DirectorState state;
  final ValueChanged<DirectorImageRole> onRemove;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Wrap(
        spacing: 8,
        children: [
          for (final image in state.references)
            InputChip(
              avatar: AppImage.memory(
                image.png,
                width: directorReferenceThumbnail,
                height: directorReferenceThumbnail,
                fit: BoxFit.contain,
              ),
              label: AppText(
                '${(image.role == DirectorImageRole.target ? context.l10n.targetScreenshot : context.l10n.styleReference)}: ${image.name}',
                overflow: TextOverflow.ellipsis,
              ),
              onDeleted: state.busy ? null : () => onRemove(image.role),
            ),
        ],
      ),
      if (state.references.any((r) => r.role == DirectorImageRole.style))
        AppText(
          context
              .l10n
              .newVideosReuseVisualReferenceStudioTechnicalScenesKeepCodeLabelsEditable,
        ),
    ],
  );
}
