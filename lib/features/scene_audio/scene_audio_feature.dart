import 'application/audio_clip_preparation.dart';
import 'data/audio_preview_playback.dart';
import 'data/writing_sound_asset.dart';
import 'presentation/preset_picker/audio_preview_cubit.dart';

const backgroundMusicPreparation = AudioClipPreparation(
  readWritingSound: readWritingSoundAsset,
);

AudioPreviewCubit createAudioPreview() => AudioPreviewCubit(
  readPreset: backgroundMusicPreparation.preset,
  createPlayback: PlayerAudioPreviewPlayback.new,
);
