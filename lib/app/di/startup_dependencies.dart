import '../../features/startup/data/startup_artwork_assets.dart';
import '../../features/startup/data/startup_intro_audio.dart';
import '../../features/startup/data/startup_sound_preferences.dart';
import '../../features/startup/domain/startup_artwork.dart';

/// The window owns these resources. Reuse the preloaded artwork after bootstrap.
StartupArtworkOwner resolveStartupArtwork(StartupArtworkOwner? preloaded) =>
    preloaded ?? StartupArtworkAssets();

({StartupIntroAudio audio, StartupSoundPreferences preferences})
createStartupSound() =>
    (audio: StartupIntroAudio(), preferences: StartupSoundPreferences());
