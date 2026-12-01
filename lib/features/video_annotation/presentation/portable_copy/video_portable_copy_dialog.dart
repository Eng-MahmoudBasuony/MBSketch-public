import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../l10n/app_strings.dart';
import '../../../export_session/presentation/export/export_dialog.dart'
    show ExportProgressContent;
import '../../application/video_portable_copy_cubit.dart';
import '../../domain/video_package_name.dart';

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
        text: VideoPackageName.valid(title)
            ? title
            : context.tr('Video package'),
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
  Widget build(BuildContext context) =>
      BlocBuilder<VideoPortableCopyCubit, VideoPortableCopyState>(
        bloc: widget.owner,
        builder: (context, state) => PopScope<void>(
          canPop: !state.busy,
          child: AlertDialog(
            title: Text(context.tr('Save portable copy')),
            content: SizedBox(
              width: 420,
              child: SingleChildScrollView(
                child: Form(
                  key: _form,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.tr(
                          'Copies the video, drawings and audio into one movable folder. Your original save location stays unchanged.',
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _name,
                        enabled:
                            !state.busy &&
                            state.phase != VideoPortableCopyPhase.succeeded,
                        decoration: InputDecoration(
                          labelText: context.tr('Folder name'),
                        ),
                        validator: (value) =>
                            VideoPackageName.valid(value ?? '')
                            ? null
                            : context.tr(
                                'Use a short folder name without slashes or reserved characters.',
                              ),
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
                        Text(context.tr('Cancelling copy…')),
                      if (state.phase == VideoPortableCopyPhase.failed)
                        Text(
                          context.tr(
                            'The copy could not be saved. Choose another folder or name; existing files are unchanged.',
                          ),
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      if (state.phase == VideoPortableCopyPhase.cancelled)
                        Text(context.tr('Copy cancelled.')),
                      if (state.phase == VideoPortableCopyPhase.succeeded) ...[
                        Text(
                          context.tr(
                            'Portable copy saved. Open its folder to resume on another location.',
                          ),
                        ),
                        const SizedBox(height: 12),
                        SelectableText(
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
              TextButton(
                onPressed: state.phase == VideoPortableCopyPhase.cancelling
                    ? null
                    : state.busy
                    ? widget.owner.cancel
                    : () => Navigator.of(context).pop(),
                child: Text(context.tr(state.busy ? 'Cancel' : 'Close')),
              ),
              if (!state.busy &&
                  state.phase != VideoPortableCopyPhase.succeeded)
                FilledButton(
                  onPressed: _start,
                  child: Text(context.tr('Choose folder and save copy')),
                ),
            ],
          ),
        ),
      );
}
