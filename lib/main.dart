import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'infrastructure/appearance_store.dart';
import 'infrastructure/startup_artwork_assets.dart';
import 'infrastructure/startup_sound_preferences.dart';
import 'presentation/editor_app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    for (final font in ['JetBrainsMono', 'Kalam']) {
      yield LicenseEntryWithLineBreaks([
        font,
      ], await rootBundle.loadString('assets/fonts/$font-OFL.txt'));
    }
  });
  // Restore appearance before the first Flutter frame. These light assets are
  // independent of project rendering; the editor takes ownership after runApp.
  final appearance = PreferencesAppearanceStore().read();
  final sound = StartupSoundPreferences().readEnabled();
  final artwork = StartupArtworkAssets();
  await artwork.load();
  runApp(
    OpenDoodlerApp(
      showDemo: const bool.fromEnvironment('DEMO'),
      initialAppearance: await appearance,
      initialStartupSoundEnabled: await sound,
      startupArtwork: artwork,
    ),
  );
}
