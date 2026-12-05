import 'widgets/export_format_option.dart';
export 'export_choice_cubit.dart';
export 'widgets/export_progress_content.dart';
import 'export_choice_cubit.dart';

import 'package:mbsketch/l10n/app_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/document/domain/project.dart';
import 'widgets/export_summary.dart';
import '../../../design_system/presentation/buttons/app_button.dart';
import '../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../design_system/presentation/typography/app_text.dart';

class ExportDialog extends StatelessWidget {
  const ExportDialog({
    super.key,
    required this.settings,
    required this.projectTitle,
    required this.duration,
    required this.mp4,
    required this.proRes,
    this.initialFormat,
    this.onFormatChanged,
    this.outputControls,
    this.headerControls,
    this.canExport = true,
  });
  final ProjectSettings settings;
  final String projectTitle;
  final double duration;
  final bool mp4, proRes;
  final String? initialFormat;
  final ValueChanged<String>? onFormatChanged;
  final Widget? outputControls, headerControls;
  final bool canExport;
  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => ExportChoiceCubit.forSettings(
      settings,
      mp4: mp4,
      proRes: proRes,
      initialFormat: initialFormat,
    ),
    child: BlocBuilder<ExportChoiceCubit, ExportChoiceState>(
      builder: (context, state) {
        final colors = Theme.of(context).colorScheme;
        final availability = context.read<ExportChoiceCubit>().availability!;
        String? reason(ExportFormatIssue? issue) => switch (issue) {
          ExportFormatIssue.transparency =>
            context.l10n.mp4CannotPreserveTransparencyChooseMovPng,
          ExportFormatIssue.alphaCodec =>
            context.l10n.chooseProRes4444ProjectSettingsAlpha,
          ExportFormatIssue.platform =>
            context.l10n.exportUnavailableOnPlatform,
          null => null,
        };
        Widget option(
          String id,
          IconData icon,
          String title,
          String subtitle,
          String badge,
          String? disabled,
        ) => ExportFormatOption(
          icon: icon,
          title: title,
          subtitle: subtitle,
          badge: badge,
          disabledReason: disabled,
          selected: state.format == id,
          onSelected: () {
            context.read<ExportChoiceCubit>().select(id);
            onFormatChanged?.call(id);
          },
        );

        return AppDialog.alert(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: Row(
            children: [
              Icon(Icons.movie_creation_outlined, color: colors.primary),
              const SizedBox(width: 12),
              Expanded(child: AppText(context.l10n.exportProject)),
            ],
          ),
          content: SizedBox(
            width: 640,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppText.title(
                    projectTitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  ?headerControls,
                  ?outputControls,
                  const SizedBox(height: 8),
                  ExportSummary(settings: settings, duration: duration),
                  const SizedBox(height: 16),
                  AppText(
                    context.l10n.chooseFormatFitsNextStep,
                    style: TextStyle(color: colors.onSurfaceVariant),
                  ),
                  const SizedBox(height: 16),
                  option(
                    'mp4',
                    Icons.play_circle_outline,
                    'MP4 · H.264',
                    context.l10n.readyShareOnSocialMediaPlayOnMostDevices,
                    context.l10n.compactVideoIncludesAudio,
                    reason(availability.mp4Issue),
                  ),
                  option(
                    'mov',
                    Icons.video_file_outlined,
                    'MOV · ${settings.movCodec.label}',
                    context.l10n.highQualityVideoEditingFinalCutOtherEditors,
                    settings.isTransparent
                        ? context.l10n.transparentBackgroundIncludesAudio
                        : context.l10n.editingQualityLargerFileIncludesAudio,
                    reason(availability.movIssue),
                  ),
                  option(
                    'zip',
                    Icons.photo_library_outlined,
                    context.l10n.pngFramesZip,
                    context
                        .l10n
                        .numberedImageSequenceCompositingAnimationWorkflows,
                    settings.isTransparent
                        ? context.l10n.preservesTransparencyNoAudio
                        : context.l10n.losslessImagesNoAudio,
                    null,
                  ),
                  AppText.caption(
                    context.l10n.youLlChooseFileNameDestinationAfterRendering,
                  ),
                ],
              ),
            ),
          ),
          actionsPadding: const EdgeInsetsDirectional.fromSTEB(24, 0, 24, 20),
          actions: [
            AppButton.text(
              onPressed: () => Navigator.pop(context),
              child: AppText(context.l10n.cancel),
            ),
            AppButton.primaryIcon(
              onPressed: canExport
                  ? () => Navigator.pop(context, state.format)
                  : null,
              icon: const Icon(Icons.file_download_outlined),
              label: AppText(context.l10n.startExport),
            ),
          ],
        );
      },
    ),
  );
}
