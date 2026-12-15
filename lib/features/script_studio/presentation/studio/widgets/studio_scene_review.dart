import 'package:flutter/material.dart';

import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/fields/app_text_field.dart';
import '../../../../../core/document/domain/project.dart';
import '../../../../../core/rendering/artwork.dart';
import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import '../../../domain/sessions/studio_cubit.dart';
import '../../../domain/studio_document.dart';
import 'studio_element_tile.dart';
import 'studio_preview.dart';

class StudioSceneReview extends StatelessWidget {
  const StudioSceneReview({
    super.key,
    required this.state,
    required this.scene,
    required this.cubit,
    required this.settings,
    required this.artworks,
    required this.revision,
    required this.onChoose,
    required this.onRedraw,
  });
  final StudioState state;
  final StudioScene scene;
  final StudioCubit cubit;
  final ProjectSettings settings;
  final ArtworkStore artworks;
  final TextEditingController revision;
  final ValueChanged<int> onChoose;
  final ValueChanged<int> onRedraw;
  Widget _compositionReview(BuildContext context) {
    final issues = studioCompositionWarnings(scene);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppText(
              context.l10n.compositionReview,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            DropdownButton<String>(
              key: const ValueKey('studio-scene-layout'),
              isExpanded: true,
              value: scene.layout,
              items: [
                for (final layout in studioLayouts)
                  DropdownMenuItem(
                    value: layout,
                    child: AppText(switch (layout) {
                      'hub' => context.l10n.centralIdeaBranches,
                      'process' => context.l10n.sequentialSteps,
                      'comparison' => context.l10n.twoColumnComparison,
                      _ => context.l10n.customLayout,
                    }),
                  ),
              ],
              onChanged: state.busy || !scene.fitsBuiltInLayout
                  ? null
                  : (value) {
                      if (value != null) cubit.setSceneLayout(value);
                    },
            ),
            AppText(
              context
                  .l10n
                  .checkFocalIdeaReadableCaptionsMeaningfulConnectionsBeforeApproval,
            ),
            for (final issue in issues)
              AppText('• ${context.localizeMessage(issue)}'),
            AppButton.textIcon(
              key: const ValueKey('studio-improve-composition'),
              onPressed: state.busy ? null : cubit.improveComposition,
              icon: const Icon(Icons.auto_fix_high),
              label: AppText(context.l10n.improveComposition),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final wide = constraints.maxWidth > 850;
      final ready = state.document.ready(scene);
      final approved = state.document.approved.contains(scene.id);
      final selector = SizedBox(
        width: wide ? 230 : null,
        height: wide ? null : (constraints.maxHeight * .25).clamp(48.0, 130.0),
        child: ListView(
          children: [
            for (final entry in state.document.scenes.indexed)
              ListTile(
                selected: state.selected == entry.$1,
                leading: Icon(
                  state.document.approved.contains(entry.$2.id)
                      ? Icons.check_circle
                      : Icons.movie_outlined,
                ),
                title: AppText('${entry.$1 + 1}. ${entry.$2.title}'),
                onTap: state.busy ? null : () => cubit.select(entry.$1),
              ),
          ],
        ),
      );
      final details = Expanded(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            AppText(
              scene.title,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            AppText(scene.narration),
            const SizedBox(height: 8),
            AppText.caption(scene.visual),
            const SizedBox(height: 16),
            _compositionReview(context),
            if (ready)
              StudioPreview(
                document: state.document,
                scene: scene,
                settings: settings,
                artworks: artworks,
              )
            else
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: AppText(
                    context
                        .l10n
                        .sceneHasMissingDrawingsGenerateThemChooseApprovedLibraryAssets,
                  ),
                ),
              ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                AppButton.primaryIcon(
                  onPressed: state.busy || ready ? null : cubit.generateScene,
                  icon: const Icon(Icons.draw_outlined),
                  label: AppText(context.l10n.generateMissingDrawings),
                ),
                AppButton.secondaryIcon(
                  onPressed: state.busy || !ready || approved
                      ? null
                      : cubit.approveScene,
                  icon: const Icon(Icons.check),
                  label: AppText(
                    (approved
                        ? context.l10n.approved
                        : context.l10n.approveSceneSaveDrawings),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            for (final (index, element) in scene.elements.indexed)
              StudioElementTile(
                element: element,
                asset: element.isText ? null : state.document.assetFor(element),
                reused:
                    !element.isText &&
                    state.library.any((a) => a.id == element.assetId),
                onChoose: state.busy ? null : () => onChoose(index),
                onRedraw: state.busy ? null : () => onRedraw(index),
              ),
            const Divider(),
            AppTextField(
              controller: revision,
              enabled: !state.busy,
              maxLength: 1000,
              decoration: InputDecoration(
                labelText: context.l10n.describeChangeScene,
              ),
            ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: AppButton.textIcon(
                onPressed: state.busy
                    ? null
                    : () async {
                        await cubit.reviseScene(revision.text);
                      },
                icon: const Icon(Icons.edit_outlined),
                label: AppText(context.l10n.reviseSceneOnly),
              ),
            ),
          ],
        ),
      );
      return wide
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [selector, const VerticalDivider(), details],
            )
          : Column(children: [selector, const Divider(), details]);
    },
  );
}
