import 'package:mbsketch/l10n/app_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/document/domain/project.dart';
import 'widgets/export_summary.dart';
import '../../../design_system/presentation/buttons/app_button.dart';
import '../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../design_system/presentation/feedback/app_progress_indicator.dart';
import '../../../design_system/presentation/typography/app_text.dart';

class ExportChoiceState {
  const ExportChoiceState(this.format);
  final String format;
  ExportChoiceState copyWith({String? format}) =>
      ExportChoiceState(format ?? this.format);
}

class ExportChoiceCubit extends Cubit<ExportChoiceState> {
  ExportChoiceCubit(Set<String> formats, {String? initialFormat})
    : available = Set.unmodifiable(formats),
      super(
        ExportChoiceState(
          initialFormat != null && formats.contains(initialFormat)
              ? initialFormat
              : formats.first,
        ),
      );
  final Set<String> available;
  void select(String format) {
    if (available.contains(format)) emit(state.copyWith(format: format));
  }
}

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
    create: (_) => ExportChoiceCubit({
      if (settings.isTransparent && proRes && settings.movCodec.supportsAlpha)
        'mov',
      if (mp4 && !settings.isTransparent) 'mp4',
      if (proRes &&
          (!settings.isTransparent || settings.movCodec.supportsAlpha))
        'mov',
      'zip',
    }, initialFormat: initialFormat),
    child: BlocBuilder<ExportChoiceCubit, ExportChoiceState>(
      builder: (context, state) {
        final colors = Theme.of(context).colorScheme;
        Widget option(
          String id,
          IconData icon,
          String title,
          String subtitle,
          String badge,
          String? disabled,
        ) {
          final selected = state.format == id;
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Semantics(
              selected: selected,
              enabled: disabled == null,
              child: Material(
                color: selected
                    ? colors.primaryContainer.withValues(alpha: .35)
                    : colors.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(
                    color: selected ? colors.primary : colors.outlineVariant,
                    width: selected ? 2 : 1,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: disabled == null
                      ? () {
                          context.read<ExportChoiceCubit>().select(id);
                          onFormatChanged?.call(id);
                        }
                      : null,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          icon,
                          color: disabled == null
                              ? colors.primary
                              : colors.onSurfaceVariant,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              AppText(
                                title,
                                style: Theme.of(context).textTheme.titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w600),
                              ),
                              const SizedBox(height: 5),
                              AppText(
                                disabled ?? subtitle,
                                style: TextStyle(
                                  color: disabled == null
                                      ? colors.onSurfaceVariant
                                      : colors.error,
                                  height: 1.4,
                                ),
                              ),
                              if (disabled == null) ...[
                                const SizedBox(height: 8),
                                AppText(
                                  badge,
                                  style: TextStyle(
                                    color: colors.primary,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(
                          selected
                              ? Icons.check_circle
                              : Icons.radio_button_unchecked,
                          color: selected ? colors.primary : colors.outline,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        }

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
                    settings.isTransparent
                        ? context.l10n.mp4CannotPreserveTransparencyChooseMovPng
                        : !mp4
                        ? context.l10n.exportUnavailableOnPlatform
                        : null,
                  ),
                  option(
                    'mov',
                    Icons.video_file_outlined,
                    'MOV · ${settings.movCodec.label}',
                    context.l10n.highQualityVideoEditingFinalCutOtherEditors,
                    settings.isTransparent
                        ? context.l10n.transparentBackgroundIncludesAudio
                        : context.l10n.editingQualityLargerFileIncludesAudio,
                    settings.isTransparent && !settings.movCodec.supportsAlpha
                        ? context.l10n.chooseProRes4444ProjectSettingsAlpha
                        : !proRes
                        ? context.l10n.exportUnavailableOnPlatform
                        : null,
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

class ExportProgressContent extends StatelessWidget {
  const ExportProgressContent({super.key, required this.progress});
  final double progress;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SizedBox(
      width: 420,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 12),
          Icon(Icons.movie_creation_outlined, size: 42, color: colors.primary),
          const SizedBox(height: 20),
          AppText(
            '${(progress.clamp(0, 1) * 100).round()}%',
            textDirection: TextDirection.ltr,
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: AppLinearProgressIndicator(
              value: progress < 1 ? progress.clamp(0, 1) : null,
              minHeight: 8,
            ),
          ),
          const SizedBox(height: 16),
          AppText(
            progress < 1
                ? (context.l10n.renderingProjectFrames)
                : (context.l10n.finalizingExportFile),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          AppText.caption(
            context.l10n.chooseWhereSaveWhenRenderingComplete,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
