import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../l10n/app_strings.dart';
import 'widgets/camera_movement_fields.dart';
import 'camera_draft_cubit.dart';
import '../../../focus/domain/focus_targets.dart';
import '../../../design_system/presentation/buttons/app_button.dart';
import '../../../design_system/presentation/buttons/app_icon_button.dart';
import '../../../design_system/presentation/typography/app_text.dart';

class CameraPanel extends StatefulWidget {
  const CameraPanel({
    super.key,
    required this.draft,
    required this.onCancel,
    required this.onSave,
    required this.onDelete,
    required this.onPreview,
    required this.onCurrentView,
    this.previewing = false,
  });
  final CameraDraftCubit draft;
  final VoidCallback onCancel, onSave, onDelete, onPreview, onCurrentView;
  final bool previewing;
  @override
  State<CameraPanel> createState() => _CameraPanelState();
}

class _CameraPanelState extends State<CameraPanel> {
  final form = GlobalKey<FormState>();
  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<CameraDraftCubit, CameraDraftState>(
    bloc: widget.draft,
    builder: (context, state) {
      final f = state.focus;
      return Material(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  AppText(
                    context.l10n.camera,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const Spacer(),
                  AppIconButton(
                    tooltip: context.l10n.backLibrary,
                    onPressed: widget.onCancel,
                    icon: const Icon(Icons.arrow_back),
                  ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Form(
                  key: form,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SegmentedButton<CameraCreationMode>(
                        segments: [
                          ButtonSegment(
                            value: CameraCreationMode.focus,
                            label: AppText(context.l10n.focusOnElements),
                            enabled:
                                widget.draft.targets.isNotEmpty || f != null,
                          ),
                          ButtonSegment(
                            value: CameraCreationMode.free,
                            label: AppText(context.l10n.freeMovement),
                          ),
                        ],
                        selected: {state.mode},
                        onSelectionChanged: widget.previewing
                            ? null
                            : (v) => widget.draft.mode(v.single),
                        showSelectedIcon: false,
                      ),
                      const SizedBox(height: 16),
                      if (f != null) ...[
                        AppText(
                          widget.draft.scene.graphics
                              .where((g) => f.targetIds.contains(g.id))
                              .map((g) => g.name)
                              .join(' · '),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        AppButton.secondaryIcon(
                          key: const ValueKey('focus-refresh-framing'),
                          onPressed:
                              widget.previewing ||
                                  !FocusTargets(
                                    widget.draft.scene,
                                    f.targetIds,
                                  ).canRefresh
                              ? null
                              : widget.draft.refreshFraming,
                          icon: const Icon(Icons.refresh),
                          label: AppText(context.l10n.updateFramingElements),
                        ),
                      ],
                      const SizedBox(height: 12),
                      SegmentedButton<bool>(
                        segments: [
                          ButtonSegment(
                            value: false,
                            label: AppText(context.l10n.startFrame),
                          ),
                          ButtonSegment(
                            value: true,
                            label: AppText(context.l10n.endFrame),
                          ),
                        ],
                        selected: {state.endFrame},
                        onSelectionChanged: widget.previewing
                            ? null
                            : (v) => widget.draft.selectFrame(v.single),
                        showSelectedIcon: false,
                      ),
                      const SizedBox(height: 12),
                      AppButton.secondaryIcon(
                        onPressed:
                            widget.previewing || (f != null && !state.endFrame)
                            ? null
                            : widget.onCurrentView,
                        icon: const Icon(Icons.fit_screen),
                        label: AppText(context.l10n.useCurrentView),
                      ),
                      const SizedBox(height: 12),
                      AppText.caption(
                        context.l10n.cameraTimesRelativeCurrentScene,
                      ),
                      const SizedBox(height: 8),
                      AppText.caption(
                        context
                            .l10n
                            .framingPreviewShowsCompletedArtworkScenePlaybackKeepsDrawingTiming,
                      ),
                      const SizedBox(height: 8),
                      CameraMovementFields(
                        draft: widget.draft,
                        state: state,
                        previewing: widget.previewing,
                      ),
                      if (state.error != null)
                        AppText(
                          context.localizeMessage(state.error!),
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      const SizedBox(height: 12),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppButton.secondaryIcon(
                    onPressed: state.error == null
                        ? () {
                            if (form.currentState!.validate()) {
                              widget.onPreview();
                            }
                          }
                        : null,
                    icon: Icon(
                      widget.previewing ? Icons.stop : Icons.play_arrow,
                    ),
                    label: AppText(
                      (widget.previewing
                          ? context.l10n.stopPreviewMenuAction
                          : context.l10n.previewMovement),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: AppButton.primary(
                          onPressed: state.error == null && !widget.previewing
                              ? () {
                                  if (form.currentState!.validate()) {
                                    widget.onSave();
                                  }
                                }
                              : null,
                          child: AppText(context.l10n.saveMovement),
                        ),
                      ),
                      const SizedBox(width: 8),
                      AppButton.text(
                        onPressed: widget.onCancel,
                        child: AppText(context.l10n.cancel),
                      ),
                    ],
                  ),
                  if (widget.draft.originalId != null ||
                      widget.draft.originalFocusId != null)
                    AppButton.textIcon(
                      onPressed: widget.onDelete,
                      icon: const Icon(Icons.delete_outline),
                      label: AppText(context.l10n.deleteMovement),
                      style: TextButton.styleFrom(
                        foregroundColor: Theme.of(context).colorScheme.error,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );
}
