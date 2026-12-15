import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/document/domain/output_variant.dart';
import '../../../../../core/document/domain/project.dart';
import '../../../../../core/media/video_encoder.dart';
import '../../../../../core/rendering/artwork.dart';
import '../../../../design_system/presentation/dialog_completion.dart';
import '../../../../export_session/presentation/export/export_dialog.dart';
import '../../../../export_session/presentation/export/widgets/output_version_selector.dart';
import '../../../../output_variants/domain/output_composition.dart';
import '../../../../output_variants/domain/use_cases/output_version_operation.dart';
import '../../../../output_variants/presentation/output_editor/output_variants_route.dart';
import '../../../../platform_export/presentation/platform_destination/platform_destination_dialog.dart';
import '../../../../platform_export/presentation/platform_destination/platform_export_cubit.dart';
import '../../../domain/document/editor_cubit.dart';

typedef EditorExportChoice = ({
  String format,
  List<String> targets,
  Set<String> destinations,
  Map<String, String> preferred,
});

/// Owns the chooser and its temporary delivery state until route removal.
/// The editor and artwork store are borrowed for interactive output preparation.
Future<EditorExportChoice?> chooseEditorExport(
  BuildContext context, {
  required EditorCubit editor,
  required ArtworkStore art,
  required DoodleProject source,
  required double sourceDuration,
  required String? lastFormat,
  required VoidCallback stop,
}) async {
  var generalFormat = lastFormat;
  OutputVariant? output;
  bool batch = false;
  final batchIds = <String>{''};
  final deliverySession = PlatformExportCubit();
  String? format;
  try {
    final navigator = Navigator.of(context, rootNavigator: true);
    final chooser = DialogRoute<String>(
      context: context,
      themes: InheritedTheme.capture(from: context, to: navigator.context),
      builder: (_) => BlocProvider.value(
        value: deliverySession,
        child: StatefulBuilder(
          builder: (ctx, refresh) =>
              BlocBuilder<PlatformExportCubit, PlatformExportState>(
                builder: (ctx, deliveryState) => deliveryState.platforms
                    ? PlatformDestinationDialog(
                        project: editor.state.project,
                        duration: sourceDuration,
                        mp4: supportsMp4,
                        onPrepare: (destination, binding) async {
                          stop();
                          final result = await showOutputPreparation(
                            ctx,
                            editor,
                            art,
                            existing:
                                binding.variant ??
                                (binding.original
                                    ? fitOutput(
                                        editor.state.project,
                                        destination.width,
                                        destination.height,
                                        name: destination.title,
                                      )
                                    : null),
                            initialWidth: destination.width,
                            initialHeight: destination.height,
                          );
                          if (ctx.mounted && result != null) {
                            deliverySession.choose(
                              destination.sizeKey,
                              result.id,
                            );
                            refresh(() {});
                          }
                          return result != null;
                        },
                      )
                    : ExportDialog(
                        headerControls: const ExportModeSwitch(),
                        settings: output == null
                            ? source.settings
                            : source.settings.copyWith(
                                videoWidth: output!.width,
                                videoHeight: output!.height,
                              ),
                        projectTitle: source.title,
                        duration: sourceDuration,
                        mp4: supportsMp4,
                        proRes: supportsProRes,
                        initialFormat: generalFormat,
                        onFormatChanged: (value) => generalFormat = value,
                        canExport: batch
                            ? batchIds.isNotEmpty
                            : output == null ||
                                  output!.sourceRevision ==
                                      outputRevision(editor.state.project),
                        outputControls: OutputVersionSelector(
                          project: editor.state.project,
                          output: output,
                          batch: batch,
                          batchIds: batchIds,
                          onSelect: (id) => refresh(
                            () => output = id == ''
                                ? null
                                : editor.state.project.outputVariants
                                      .where((v) => v.id == id)
                                      .firstOrNull,
                          ),
                          onRemove: () {
                            final id = output!.id;
                            OutputVersionOperation(editor).remove(id);
                            refresh(() {
                              batchIds.remove(id);
                              output = null;
                            });
                          },
                          onBatch: (v) => refresh(() => batch = v),
                          onBatchItem: (id, v) => refresh(
                            () => v ? batchIds.add(id) : batchIds.remove(id),
                          ),
                          onPrepare: () async {
                            stop();
                            final result = await showOutputPreparation(
                              ctx,
                              editor,
                              art,
                              existing: output,
                            );
                            if (ctx.mounted && result != null) {
                              refresh(() => output = result);
                            }
                          },
                        ),
                      ),
              ),
        ),
      ),
    );
    final popped = navigator.push(chooser);
    format = await waitForDialogCompletion(chooser, popped);

    if (format == null) return null;
    return (
      format: format,
      targets: batch ? batchIds.toList(growable: false) : [output?.id ?? ''],
      destinations: deliverySession.state.selected,
      preferred: deliverySession.state.preferred,
    );
  } finally {
    await deliverySession.close();
  }
}
