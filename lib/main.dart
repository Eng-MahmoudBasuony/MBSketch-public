import 'package:flutter/material.dart';

import 'features/appearance/data/appearance_store.dart';
import 'app/bootstrap/font_licenses.dart';
import 'features/startup/data/startup_artwork_assets.dart';
import 'features/startup/data/startup_sound_preferences.dart';
import 'app/bootstrap/mbsketch_app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  registerFontLicenses();
  // Restore appearance before the first Flutter frame. These light assets are
  // independent of project rendering; the editor takes ownership after runApp.
  final appearance = PreferencesAppearanceStore().read();
  final sound = StartupSoundPreferences().readEnabled();
  final artwork = StartupArtworkAssets();
  await artwork.load();
  runApp(
    MBSketchApp(
      showDemo: const bool.fromEnvironment('DEMO'),
      initialAppearance: await appearance,
      initialStartupSoundEnabled: await sound,
      startupArtwork: artwork,
    ),
  );
}
