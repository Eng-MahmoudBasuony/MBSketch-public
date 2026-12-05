import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../l10n/app_strings.dart';
import '../../../export_session/presentation/export/export_dialog.dart'
    show ExportProgressContent;
import '../../application/video_portable_copy_cubit.dart';
import '../../domain/video_package_name.dart';
import '../../../design_system/presentation/buttons/app_button.dart';
import '../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../design_system/presentation/fields/app_text_field.dart';
import '../../../design_system/presentation/typography/app_selectable_text.dart';
import '../../../design_system/presentation/typography/app_text.dart';

/// Borrows a copy owner. The route composition closes it after this modal ends,
/// before releasing document/source directory grants.
class VideoPortableCopyDialog extends StatefulWidget {
  const VideoPortableCopyDialog({super.key, required this.owner});
  final VideoPortableCopyCubit owner;
  @override
  State<VideoPortableCopyDialog> createState() =>
      _VideoPortableCopyDialogState();
}

class _VideoPortableCopyDialogState extends State<VideoPortableCopyDialog> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      final title = widget.owner.snapshot.document.title;
      _name = TextEditingController(
        text: VideoPackageName.valid(title) ? title : context.l10n.videoPackage,
      );
      _initialized = true;
    }
  }

  bool _initialized = false;
  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    if (widget.owner.state.busy || !_form.currentState!.validate()) return;
    await widget.owner.start(_name.text);
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<VideoPortableCopyCubit, VideoPortableCopyState>(
    bloc: widget.owner,
    builder: (context, state) => PopScope<void>(
      canPop: !state.busy,
      child: AppDialog.alert(
        title: AppText(context.l10n.savePortableCopy),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Form(
              key: _form,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppText(
                    context
                        .l10n
                        .copiesVideoDrawingsAudioIntoOneMovableFolderOriginalSaveLocationStays,
                  ),
                  const SizedBox(height: 16),
                  AppTextField.form(
                    controller: _name,
                    enabled:
                        !state.busy &&
                        state.phase != VideoPortableCopyPhase.succeeded,
                    decoration: InputDecoration(
                      labelText: context.l10n.folderName,
                    ),
                    validator: (value) => VideoPackageName.valid(value ?? '')
                        ? null
                        : context
                              .l10n
                              .useShortFolderNameWithoutSlashesReservedCharacters,
                    onFieldSubmitted: (_) => _start(),
                  ),
                  const SizedBox(height: 16),
                  if (state.busy)
                    ExportProgressContent(
                      progress: state.total == 0
                          ? 0
                          : state.copied / state.total,
                    ),
                  if (state.phase == VideoPortableCopyPhase.cancelling)
                    AppText(context.l10n.cancellingCopy),
                  if (state.phase == VideoPortableCopyPhase.failed)
                    AppText(
                      context
                          .l10n
                          .copyCouldNotSavedChooseAnotherFolderNameExistingFilesUnchanged,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  if (state.phase == VideoPortableCopyPhase.cancelled)
                    AppText(context.l10n.copyCancelled),
                  if (state.phase == VideoPortableCopyPhase.succeeded) ...[
                    AppText(
                      context
                          .l10n
                          .portableCopySavedOpenFolderResumeOnAnotherLocation,
                    ),
                    const SizedBox(height: 12),
                    AppSelectableText(
                      state.path!,
                      textDirection: TextDirection.ltr,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        actions: [
          AppButton.text(
            onPressed: state.phase == VideoPortableCopyPhase.cancelling
                ? null
                : state.busy
                ? widget.owner.cancel
                : () => Navigator.of(context).pop(),
            child: AppText(
              (state.busy ? context.l10n.cancel : context.l10n.close),
            ),
          ),
          if (!state.busy && state.phase != VideoPortableCopyPhase.succeeded)
            AppButton.primary(
              onPressed: _start,
              child: AppText(context.l10n.chooseFolderSaveCopy),
            ),
        ],
      ),
    ),
  );
}
