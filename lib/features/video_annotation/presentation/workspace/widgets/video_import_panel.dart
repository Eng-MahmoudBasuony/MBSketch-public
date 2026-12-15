import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/feedback/app_progress_indicator.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import '../video_workspace_files.dart';
import '../video_workspace_import_cubit.dart';

/// Shows preparation and file recovery separately from the active workspace.
/// The route retains all file and import leases.
class VideoImportPanel extends StatelessWidget {
  const VideoImportPanel({
    super.key,
    required this.state,
    required this.onImport,
    this.files,
  });
  final VideoWorkspaceImportState state;
  final VoidCallback onImport;
  final VideoWorkspaceFiles? files;
  @override
  Widget build(BuildContext context) {
    final idle =
        state.phase == VideoWorkspaceImportPhase.idle ||
        state.phase == VideoWorkspaceImportPhase.failed;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppText(
              context.l10n.importVideoPauseOnTargetThenDrawReviewTracking,
            ),
            const SizedBox(height: 16),
            if (!idle) ...[
              const AppProgressIndicator(),
              const SizedBox(height: 12),
              AppText(switch (state.phase) {
                VideoWorkspaceImportPhase.choosing =>
                  context.l10n.chooseVideoFile,
                VideoWorkspaceImportPhase.inspecting =>
                  context.l10n.checkingVideoFramesSourceIdentity,
                _ => context.l10n.preparingPreview,
              }),
            ],
            if (state.phase == VideoWorkspaceImportPhase.failed)
              AppText(
                (state.cleanupError == null
                    ? context.l10n.videoCouldNotPrepared
                    : context.l10n.closeWorkspaceRetryImportingVideo),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            if (idle)
              AppButton.primaryIcon(
                onPressed: state.cleanupError == null ? onImport : null,
                icon: const Icon(Icons.video_file_outlined),
                label: AppText(context.l10n.importVideo),
              ),
            if (idle && files != null) ...[
              const SizedBox(height: 12),
              BlocBuilder<VideoWorkspaceFiles, VideoWorkspaceFilesState>(
                bloc: files!,
                builder: (context, fileState) => Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (fileState.choosing) const AppProgressIndicator(),
                    if (fileState.error != null)
                      AppText(
                        (fileState.needsSource
                            ? context
                                  .l10n
                                  .locateOriginalVideoContentWillVerifiedBeforeReopening
                            : context.l10n.videoDocumentCouldNotOpened),
                      ),
                    if (fileState.needsSource)
                      AppButton.primaryIcon(
                        onPressed: fileState.choosing
                            ? null
                            : files!.relinkMissingSource,
                        icon: const Icon(Icons.link),
                        label: AppText(context.l10n.locateOriginalVideo),
                      ),
                    AppButton.secondaryIcon(
                      onPressed: fileState.choosing ? null : files!.open,
                      icon: const Icon(Icons.folder_open),
                      label: AppText(
                        context.l10n.openVideoDocumentPortableFolder,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
