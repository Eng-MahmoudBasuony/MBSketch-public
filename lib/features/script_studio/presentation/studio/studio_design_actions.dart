part of 'studio_dialog.dart';

extension _StudioDesignActions on _StudioDialogState {
  Future<void> _chooseFont(
    StudioTextRole role, {
    StudioTextLanguage? language,
  }) async {
    _saveTimer?.cancel();
    await cubit.saveInput(script.text, brief.text);
    if (!mounted) return;
    try {
      final selected = await pickAppTextFont(
        context,
        importFont: () => pickBytes(['ttf', 'otf']),
      );
      if (selected == null || !mounted) return;
      final font = StudioTextFont(name: selected.$1, data: selected.$2);
      await cubit.setTextFont(role, font, language: language);
    } catch (_) {
      if (mounted) {
        AppFeedback.show(
          context,
          context.l10n.unableOpenFontFile,
          kind: FeedbackKind.error,
        );
      }
    }
  }

  Future<void> _setLanguageMode(StudioTextRole role, bool enabled) async {
    _saveTimer?.cancel();
    await cubit.saveInput(script.text, brief.text);
    if (mounted) await cubit.setTextLanguageMode(role, enabled);
  }

  Future<void> _changeStyle(String value) async {
    _saveTimer?.cancel();
    await cubit.saveInput(script.text, brief.text);
    if (mounted) await cubit.setDrawingStyle(value);
  }

  Future<void> _selectProfile(Future<DesignProfile?> Function() choose) async {
    _saveTimer?.cancel();
    await cubit.saveInput(script.text, brief.text);
    if (!mounted) return;
    final snapshot = cubit.state.document;
    final profile = await choose();
    if (!mounted || profile == null || cubit.state.document != snapshot) {
      return;
    }
    await cubit.setProfile(profile);
  }
}
