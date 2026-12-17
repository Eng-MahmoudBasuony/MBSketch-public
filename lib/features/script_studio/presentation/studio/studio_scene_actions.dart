part of 'studio_dialog.dart';

extension _StudioSceneActions on _StudioDialogState {
  Future<void> _chooseAsset(int index) async {
    final scene = cubit.state.scene;
    if (scene == null) return;
    final values = cubit.assetChoicesFor(scene.elements[index]);
    final result = await _chooseApprovedDrawing(context, values);
    if (!mounted || result == null || !identical(scene, cubit.state.scene)) {
      return;
    }
    await cubit.useAsset(index, result);
  }

  Future<void> _redraw(int index) async {
    final scene = cubit.state.scene;
    if (scene == null) return;
    final instruction = await _requestDrawingChange(context);
    if (!mounted || !identical(scene, cubit.state.scene)) return;
    if (instruction != null && instruction.trim().isNotEmpty) {
      await cubit.redrawElement(index, instruction);
    }
  }

  Future<void> _openReference(BuildContext context, StudioState state) async {
    try {
      final scenes = await openReferenceStudio(
        context,
        projectId: cubit.projectId,
        planner: cubit.ai,
        model: state.model,
        canvas: widget.settings.size,
        artworks: cubit.artworks,
        initialReference: widget.visualReference,
        initialProfile: state.document.profile,
      );
      if (scenes != null && context.mounted) {
        Navigator.pop(
          context,
          scenes
              .where(
                (scene) =>
                    scene.sourceJson[referenceRepairKey] == true ||
                    !widget.existingSceneIds.contains(scene.id),
              )
              .toList(),
        );
      }
    } catch (_) {
      if (context.mounted) {
        AppFeedback.show(
          context,
          context.l10n.unableOpenVisualReferenceStudioProjectUnchanged,
          kind: FeedbackKind.error,
        );
      }
    }
  }

  Future<void> _addApproved(BuildContext context) async {
    _saveTimer?.cancel();
    await cubit.saveInput(script.text, brief.text);
    if (context.mounted && cubit.state.message.isEmpty) {
      Navigator.pop(
        context,
        cubit
            .approvedScenes()
            .where((scene) => !widget.existingSceneIds.contains(scene.id))
            .toList(),
      );
    }
  }
}
