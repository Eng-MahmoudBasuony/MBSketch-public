import 'dart:async';
import 'dart:convert';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/document/domain/project.dart';
import '../../../../core/media/audio_source.dart';
import '../../../../l10n/app_strings.dart';
import '../../../design_system/presentation/settings/settings_widgets.dart';
import '../../../design_system/presentation/buttons/app_button.dart';
import '../../../design_system/presentation/buttons/app_icon_button.dart';
import '../../../design_system/presentation/feedback/app_progress_indicator.dart';
import '../../../design_system/presentation/typography/app_text.dart';

class AudioPreviewState {
  const AudioPreviewState({this.id, this.loading = false, this.error = false});
  final String? id;
  final bool loading, error;
}

class AudioPreviewCubit extends Cubit<AudioPreviewState> {
  AudioPreviewCubit() : super(const AudioPreviewState());
  AudioPlayer? _player;
  StreamSubscription<void>? _complete;
  Future<void> _pending = Future.value();
  int _generation = 0;
  bool _closing = false;

  void toggle(String id) {
    if (_closing) return;
    final generation = ++_generation;
    final stop = state.id == id;
    emit(AudioPreviewState(id: stop ? null : id, loading: !stop));
    _pending = _pending.then((_) async {
      try {
        await _player?.stop();
        if (_closing || generation != _generation || stop) return;
        final data = await rootBundle.load('assets/sounds/writing_$id.wav');
        final source = await prepareAudioSource(
          AudioClip(
            name: '$id.wav',
            data: base64Encode(
              data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
            ),
          ),
        );
        if (_closing || generation != _generation) return;
        if (_player == null) {
          _player = AudioPlayer();
          _complete = _player!.onPlayerComplete.listen((_) {
            if (!_closing && !state.loading) emit(const AudioPreviewState());
          });
        }
        await _player!.setReleaseMode(ReleaseMode.stop);
        await _player!.setSource(source);
        await _player!.setVolume(.35);
        if (_closing || generation != _generation) return;
        await _player!.resume();
        if (!_closing && generation == _generation) {
          emit(AudioPreviewState(id: id));
        }
      } catch (_) {
        if (!_closing && generation == _generation) {
          emit(const AudioPreviewState(error: true));
        }
      }
    });
  }

  @override
  Future<void> close() async {
    if (_closing) return;
    _closing = true;
    ++_generation;
    await _pending;
    await _complete?.cancel();
    await _player?.dispose();
    return super.close();
  }
}

class AudioPresetDialog extends StatelessWidget {
  const AudioPresetDialog({super.key});
  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => AudioPreviewCubit(),
    child: BlocBuilder<AudioPreviewCubit, AudioPreviewState>(
      builder: (context, state) {
        final colors = Theme.of(context).colorScheme;
        Future<void> choose(String id) async {
          await context.read<AudioPreviewCubit>().close();
          if (context.mounted) Navigator.pop(context, id);
        }

        return SettingsDialog(
          title: Row(
            children: [
              Icon(Icons.graphic_eq, color: colors.primary),
              const SizedBox(width: 12),
              Expanded(child: AppText(context.l10n.backgroundMusicHeading)),
            ],
          ),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppText(
                    context.l10n.previewSoundThenSelectIt,
                    style: TextStyle(color: colors.onSurfaceVariant),
                  ),
                  const SizedBox(height: 18),
                  for (final item in [
                    ('pencil', 'Pencil on paper', Icons.edit_outlined),
                    ('soft', 'Soft writing', Icons.gesture),
                  ]) ...[
                    Material(
                      color: colors.surfaceContainerLow,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(
                          color: state.id == item.$1
                              ? colors.primary
                              : colors.outlineVariant,
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => choose(item.$1),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            children: [
                              Icon(item.$3, color: colors.primary),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    AppText(
                                      context.localizeMessage(item.$2),
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleSmall,
                                    ),
                                    const SizedBox(height: 4),
                                    AppText.caption(
                                      context.l10n.value12SecondsWritingSound,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              AppIconButton.outlined(
                                tooltip: (state.id == item.$1
                                    ? context.l10n.stopPreview
                                    : context.l10n.previewSound),
                                onPressed: () => context
                                    .read<AudioPreviewCubit>()
                                    .toggle(item.$1),
                                icon: state.id == item.$1 && state.loading
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: AppProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : Icon(
                                        state.id == item.$1
                                            ? Icons.stop_rounded
                                            : Icons.play_arrow_rounded,
                                      ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (state.error)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: AppText(
                        context.l10n.unablePreviewAudio,
                        style: TextStyle(color: colors.error),
                      ),
                    ),
                  AppButton.secondaryIcon(
                    onPressed: () => choose('file'),
                    icon: const Icon(Icons.audio_file_outlined),
                    label: AppText(context.l10n.chooseAudioFile),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            AppButton.text(
              onPressed: () => Navigator.pop(context),
              child: AppText(context.l10n.cancel),
            ),
          ],
        );
      },
    ),
  );
}
