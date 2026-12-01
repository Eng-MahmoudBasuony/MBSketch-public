import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../editor/application/editor_cubit.dart';
import '../../../../core/rendering/timeline.dart';
import '../../../../l10n/app_strings.dart';
import '../../../segment_preview/presentation/preview_range/widgets/project_plan_preview.dart';
import '../../../script_studio/data/studio_ai.dart';
import '../../../script_studio/data/studio_preferences.dart';
import '../../domain/reference_region_policy.dart';
import '../../data/reference_services.dart';
import '../../application/artwork_separation_cubit.dart';
import '../../domain/animation/artwork_separation_policy.dart';

Future<void> openArtworkSeparation(
  BuildContext context,
  EditorCubit editor,
) async {
  final source = editor.state.project, scene = editor.state.scene;
  final epoch = editor.documentEpoch, revision = editor.state.revision;
  final selected = scene.graphics
      .where((g) => editor.state.selection.contains(g.id))
      .toList();
  if (selected.length != 1) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          context.tr(
            'Select one reference artwork to separate its connectors.',
          ),
        ),
      ),
    );
    return;
  }
  final planner = await createStudioAi();
  ArtworkSeparationCubit? draft;
  Future<void> Function()? closeImages;
  try {
    final connection = await planner.connect();
    final preferred = (await PreferencesStudioStore().read())['model'];
    final model = connection.models.contains(preferred)
        ? preferred!
        : connection.model;
    final (_, images) = await createReferenceServices(
      regionPurpose: ReferenceRegionPurpose.independentConnectors,
    );
    closeImages = images.close;
    final cubit = ArtworkSeparationCubit(
      original: selected.single,
      images: images,
      planner: planner,
      model: model,
      vectorizer: createReferenceVectorizer(),
      artworks: editor.artworks,
    );
    draft = cubit;
    bool current() =>
        !editor.isClosed &&
        identical(source, editor.state.project) &&
        editor.documentEpoch == epoch &&
        editor.state.revision == revision &&
        editor.state.scene.id == scene.id;
    if (!context.mounted) return;
    final apply = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ArtworkSeparationDialog(
        cubit: cubit,
        onReview: () async {
          final request = cubit.state;
          bool active() =>
              current() && !cubit.isClosed && identical(request, cubit.state);
          if (!active() || request.busy || request.parts.isEmpty) {
            throw const PlanBuildCancelled();
          }
          final separated = replaceSeparatedArtwork(
            scene,
            selected.single.id,
            separateArtwork(selected.single, request.parts),
          );
          final plan = ProjectPlan.build(
            source.copyWith(scenes: [separated]),
            editor.artworks,
            isCurrent: active,
          );
          await showDialog<void>(
            context: context,
            builder: (reviewContext) => AlertDialog(
              title: const LText('Review independent element timing'),
              scrollable: true,
              content: SizedBox(
                width: 960,
                child: ProjectPlanPreview(
                  plan: plan,
                  artworks: editor.artworks,
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(reviewContext),
                  child: const LText('Close'),
                ),
              ],
            ),
          );
          return active();
        },
      ),
    );
    if (apply == true &&
        context.mounted &&
        !editor.applyArtworkSeparation(
          source: source,
          documentEpoch: epoch,
          revision: revision,
          sceneId: scene.id,
          graphicId: selected.single.id,
          parts: cubit.state.parts,
        )) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.tr('The project changed. Reopen artwork separation.'),
          ),
        ),
      );
    }
  } finally {
    try {
      await draft?.cancel();
    } finally {
      await draft?.close();
      await closeImages?.call();
      await planner.close();
    }
  }
}

class ArtworkSeparationDialog extends StatefulWidget {
  const ArtworkSeparationDialog({
    super.key,
    required this.cubit,
    required this.onReview,
  });
  final ArtworkSeparationCubit cubit;
  final Future<bool> Function() onReview;
  @override
  State<ArtworkSeparationDialog> createState() =>
      _ArtworkSeparationDialogState();
}

class _ArtworkSeparationDialogState extends State<ArtworkSeparationDialog> {
  bool reviewed = false, reviewing = false;
  @override
  Widget build(BuildContext context) =>
      BlocConsumer<ArtworkSeparationCubit, ArtworkSeparationState>(
        bloc: widget.cubit,
        listener: (_, state) {
          if (state.busy) setState(() => reviewed = false);
        },
        builder: (context, state) => AlertDialog(
          title: const LText('Separate elements for independent timing'),
          scrollable: true,
          content: SizedBox(
            width: 620,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const LText(
                  'Extract each arrow into its own element using the original pixels. Review before applying; Undo restores the original.',
                ),
                if (state.busy) const LinearProgressIndicator(),
                if (state.error.isNotEmpty) Text(context.tr(state.error)),
                for (final issue in state.details) Text(issue),
                if (state.parts.isNotEmpty) ...[
                  for (final part in state.parts) Text(part.graphic.name),
                  TextButton(
                    onPressed: reviewing
                        ? null
                        : () async {
                            setState(() => reviewing = true);
                            try {
                              final accepted = await widget.onReview();
                              if (mounted) setState(() => reviewed = accepted);
                            } catch (_) {
                              if (mounted) setState(() => reviewed = false);
                            } finally {
                              if (mounted) setState(() => reviewing = false);
                            }
                          },
                    child: const LText('Review independent element timing'),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: reviewing
                  ? null
                  : () async {
                      await widget.cubit.cancel();
                      if (context.mounted) Navigator.pop(context, false);
                    },
              child: const LText('Cancel'),
            ),
            OutlinedButton(
              onPressed: state.busy || reviewing ? null : widget.cubit.prepare,
              child: const LText('Analyze element separation'),
            ),
            FilledButton(
              onPressed:
                  !state.busy &&
                      !reviewing &&
                      reviewed &&
                      state.parts.isNotEmpty
                  ? () => Navigator.pop(context, true)
                  : null,
              child: const LText('Apply separation'),
            ),
          ],
        ),
      );
}
