import 'package:flutter/material.dart';

import '../../../../app/di/library_dependencies.dart';
import '../../../../core/document/domain/project.dart';
import '../../../appearance/presentation/appearance/appearance_cubit.dart';
import '../../../startup/domain/startup_artwork.dart';
import 'editor_window_state.dart';

class EditorWindow extends StatefulWidget {
  const EditorWindow({
    super.key,
    required this.onTheme,
    this.themeMode = ThemeMode.system,
    this.palette = AppearancePalette.reference,
    this.onPalette,
    this.startupArtwork,
    this.initialStartupSoundEnabled = true,
    this.showDemo = false,
    this.demoProjectBuilder,
    this.onWorkspaceChanged,
    this.readCatalog = EditorArtworkDefaults.catalog,
    this.readArtwork = EditorArtworkDefaults.read,
  });
  final Future<List<Map<String, dynamic>>> Function() readCatalog;
  final Future<Graphic> Function(Map<String, dynamic>) readArtwork;
  final ValueChanged<bool>? onWorkspaceChanged;
  final void Function(ThemeMode) onTheme;
  final bool showDemo;
  final Future<DoodleProject> Function()? demoProjectBuilder;
  final ThemeMode themeMode;
  final AppearancePalette palette;
  final ValueChanged<AppearancePalette>? onPalette;
  final StartupArtworkOwner? startupArtwork;
  final bool initialStartupSoundEnabled;
  @override
  State<EditorWindow> createState() => EditorWindowState();
}
