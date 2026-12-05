import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/document/domain/project.dart';
import '../../domain/audio_clip_draft.dart';

class AudioClipDraftCubit extends Cubit<AudioClipDraft> {
  AudioClipDraftCubit(AudioClip clip) : super(AudioClipDraft.fromClip(clip));
  void setStart(double value) => emit(state.copyWith(start: value));
  void setEnd(double value) => emit(state.copyWith(end: value));
  void setVolume(double value) => emit(state.copyWith(volume: value));
  void setDrawingOnly(bool value) => emit(state.copyWith(drawingOnly: value));
}
