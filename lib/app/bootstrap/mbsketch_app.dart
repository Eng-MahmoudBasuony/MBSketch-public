import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../../core/document/domain/project.dart';
import '../../features/appearance/presentation/appearance/appearance_cubit.dart';
import '../../features/appearance/presentation/language/language_cubit.dart';
import '../../features/appearance/data/appearance_store.dart';
import '../../features/appearance/data/language_store.dart';
import '../../features/design_system/presentation/feedback/app_feedback.dart';
import '../../features/design_system/presentation/theme/mbsketch_themes.dart';
import '../../features/editor/presentation/editor_window/editor_app.dart';
import '../../features/startup/data/startup_artwork_assets.dart';
import '../../l10n/app_strings.dart';

class MBSketchApp extends StatefulWidget {
  const MBSketchApp({
    super.key,
    this.showDemo = false,
    this.demoProjectBuilder,
    this.initialAppearance = const AppearanceState(),
    this.startupArtwork,
    this.initialStartupSoundEnabled = true,
  });
  final bool showDemo;
  final Future<DoodleProject> Function()? demoProjectBuilder;
  // The entrypoint preloads preferences before runApp to avoid a theme flash.
  final AppearanceState initialAppearance;
  final StartupArtworkAssets? startupArtwork;
  final bool initialStartupSoundEnabled;
  @override
  State<MBSketchApp> createState() => _MBSketchAppState();
}

class _MBSketchAppState extends State<MBSketchApp> {
  late final appearance = AppearanceCubit(
    PreferencesAppearanceStore(),
    initialState: widget.initialAppearance,
  );
  late final LanguageCubit language = LanguageCubit(PreferencesLanguageStore());
  bool workspace = false;
  static const _appearanceSaveNotice = 'appearance-save';

  @override
  void initState() {
    super.initState();
    language.load();
  }

  @override
  void dispose() {
    language.close();
    unawaited(appearance.close());
    super.dispose();
  }

  Future<void> reportAppearanceSave(
    BuildContext target,
    Future<bool> result,
  ) async {
    final saved = await result;
    if (!mounted || !target.mounted) return;
    if (saved) {
      AppFeedback.dismiss(target, _appearanceSaveNotice);
    } else {
      AppFeedback.show(
        target,
        target.l10n.appearancePreferenceNotSavedSessionKeepsChoice,
        id: _appearanceSaveNotice,
        kind: FeedbackKind.warning,
      );
    }
  }

  @override
  Widget build(BuildContext context) => MultiBlocProvider(
    providers: [
      BlocProvider.value(value: language),
      BlocProvider.value(value: appearance),
    ],
    child: BlocBuilder<AppearanceCubit, AppearanceState>(
      builder: (context, choice) => BlocBuilder<LanguageCubit, LanguageState>(
        builder: (context, state) => MaterialApp(
          locale: Locale(state.code),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          title: 'MBSketch',
          debugShowCheckedModeBanner: false,
          themeMode: choice.mode,
          theme: MBSketchThemes.build(
            Brightness.light,
            state.code,
            choice.palette,
            workspace: workspace,
          ),
          darkTheme: MBSketchThemes.build(
            Brightness.dark,
            state.code,
            choice.palette,
            workspace: workspace,
          ),
          home: Builder(
            builder: (target) => EditorWindow(
              showDemo: widget.showDemo,
              demoProjectBuilder: widget.demoProjectBuilder,
              onWorkspaceChanged: (value) {
                if (mounted && workspace != value) {
                  setState(() => workspace = value);
                }
              },
              startupArtwork: widget.startupArtwork,
              initialStartupSoundEnabled: widget.initialStartupSoundEnabled,
              themeMode: choice.mode,
              palette: choice.palette,
              onTheme: (mode) => unawaited(
                reportAppearanceSave(target, appearance.setMode(mode)),
              ),
              onPalette: (palette) => unawaited(
                reportAppearanceSave(target, appearance.setPalette(palette)),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
