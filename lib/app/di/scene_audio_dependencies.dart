import '../../features/scene_audio/data/audio_preview_playback.dart';
import '../../features/scene_audio/data/writing_sound_asset.dart';
import '../../features/scene_audio/domain/audio_clip_preparation.dart';
import '../../features/scene_audio/presentation/preset_picker/audio_preview_cubit.dart';

const backgroundMusicPreparation = AudioClipPreparation(
  readWritingSound: readWritingSoundAsset,
);

AudioPreviewCubit createAudioPreview() => AudioPreviewCubit(
  readPreset: backgroundMusicPreparation.preset,
  createPlayback: PlayerAudioPreviewPlayback.new,
);
