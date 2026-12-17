import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'widgets/scene_audio_actions_bar.dart';
import 'widgets/scene_audio_header.dart';
import 'widgets/scene_clip_list.dart';

import 'scene_audio_cubit.dart';
import '../../../editor/domain/document/editor_cubit.dart';
import '../../../../core/media/waveform_cubit.dart';
import '../../../../core/document/domain/project.dart';
import '../../../../core/platform/audio_picker.dart';
import '../../../../core/platform/file_picker_memory.dart';
import '../../../../l10n/app_strings.dart';
import '../../../design_system/presentation/fields/numeric_field.dart';
import 'widgets/audio_settings_content.dart';
import 'widgets/audio_trim_editor.dart';
import '../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../design_system/presentation/typography/app_text.dart';

part 'widgets/scene_trim_dialog.dart';
part 'scene_audio_actions.dart';
part 'widgets/scene_clip_settings.dart';

part 'scene_audio_route.dart';

class _SceneAudioDialog extends StatefulWidget {
  const _SceneAudioDialog({
    required this.cubit,
    required this.picker,
    required this.sceneDuration,
    this.initialClipId,
    required this.pickWhenEmpty,
  });
  final SceneAudioCubit cubit;
  final FilePickerMemory picker;
  final double sceneDuration;
  final String? initialClipId;
  final bool pickWhenEmpty;
  @override
  State<_SceneAudioDialog> createState() => _SceneAudioDialogState();
}

class _SceneAudioDialogState extends State<_SceneAudioDialog>
    with _SceneAudioActions {
  final scroll = ScrollController();

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    selected = widget.cubit.state.clips.any((c) => c.id == widget.initialClipId)
        ? widget.initialClipId
        : widget.cubit.state.clips.firstOrNull?.id;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await widget.cubit.prepare();
      if (mounted && widget.pickWhenEmpty && widget.cubit.state.clips.isEmpty) {
        await add();
      }
    });
  }

  @override
  Widget build(BuildContext context) =>
      BlocConsumer<SceneAudioCubit, SceneAudioState>(
        bloc: widget.cubit,
        listener: (_, _) => setState(() => applyError = null),
        builder: (context, state) {
          final clip = state.clips.where((c) => c.id == selected).firstOrNull;
          final exceedsScene = state.exceedsScene(widget.sceneDuration);
          final error = state.error ?? applyError;
          final trim = state.clips.where((c) => c.id == editing).firstOrNull;
          if (trim != null) {
            return _SceneTrimDialog(
              cubit: widget.cubit,
              trim: trim,
              close: () => setState(() => editing = null),
            );
          }
          return AppDialog.alert(
            title: AppText(context.l10n.sceneAudioClips),
            content: SizedBox(
              width: 640,
              child: Scrollbar(
                controller: scroll,
                thumbVisibility: true,
                child: SingleChildScrollView(
                  controller: scroll,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SceneAudioHeader(
                        state: state,
                        onSequential: widget.cubit.setSequential,
                        add: add,
                      ),
                      SceneClipList(
                        state: state,
                        selected: selected,
                        reorder: widget.cubit.reorder,
                        select: select,
                        trim: (id) => select(id, trim: true),
                        remove: remove,
                        replace: replace,
                      ),
                      if (clip != null)
                        _SceneClipSettings(
                          clip: clip,
                          state: state,
                          cubit: widget.cubit,
                          edit: edit,
                          remove: remove,
                        ),
                      if (state.failed.isNotEmpty)
                        AppText(
                          context.l10n.audioImportFailed(
                            state.failed.join(', '),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            actions: [
              SceneAudioActionsBar(
                state: state,
                exceedsScene: exceedsScene,
                error: error,
                extendHold: extendHold,
                onExtend: extend,
                onApply: apply,
              ),
            ],
          );
        },
      );
}
