import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../application/video_save_cubit.dart';
import '../../../application/video_workspace_files.dart';

/// File controls subscribe only to file state, never to the media frame clock.
class VideoFileActions extends StatelessWidget {
  const VideoFileActions({super.key, required this.files});
  final VideoWorkspaceFiles files;
  @override
  Widget build(BuildContext context) =>
      BlocBuilder<VideoWorkspaceFiles, VideoWorkspaceFilesState>(
        bloc: files,
        builder: (context, state) {
          final save = state.save;
          if (save == null) return const SizedBox.shrink();
          return BlocBuilder<VideoSaveCubit, VideoSaveState>(
            bloc: save,
            builder: (context, saved) {
              final busy = state.choosing || saved.saving;
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (saved.error != null || state.error != null)
                    Tooltip(
                      message: context.tr(
                        'Video document could not be saved. The previous file is unchanged.',
                      ),
                      child: Icon(
                        Icons.error_outline,
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  if (busy)
                    const Padding(
                      padding: EdgeInsets.all(12),
                      child: SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
                  IconButton(
                    tooltip: context.tr(
                      saved.dirty ? 'Save unsaved changes' : 'Save',
                    ),
                    onPressed: busy ? null : files.save,
                    icon: Icon(saved.dirty ? Icons.save_outlined : Icons.save),
                  ),
                  IconButton(
                    tooltip: context.tr('Save video document as…'),
                    onPressed: busy
                        ? null
                        : () => files.save(chooseNewDestination: true),
                    icon: const Icon(Icons.save_as_outlined),
                  ),
                ],
              );
            },
          );
        },
      );
}
