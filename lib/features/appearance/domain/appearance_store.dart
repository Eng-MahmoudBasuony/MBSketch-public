import 'package:flutter/material.dart';

/// Interface palette and brightness are independent of document artwork.
enum AppearancePalette { reference, classic }

@immutable
class AppearanceState {
  const AppearanceState({
    this.mode = ThemeMode.system,
    this.palette = AppearancePalette.reference,
  });

  final ThemeMode mode;
  final AppearancePalette palette;

  AppearanceState copyWith({ThemeMode? mode, AppearancePalette? palette}) =>
      AppearanceState(
        mode: mode ?? this.mode,
        palette: palette ?? this.palette,
      );

  /// Recover each valid field independently; unknown/malformed fields use the
  /// new-install defaults without replacing an explicit valid saved choice.
  factory AppearanceState.fromJson(Object? value) {
    if (value is! Map) return const AppearanceState();
    final modes = {for (final mode in ThemeMode.values) mode.name: mode};
    final palettes = {
      for (final palette in AppearancePalette.values) palette.name: palette,
    };
    return AppearanceState(
      mode: modes[value['mode']] ?? ThemeMode.system,
      palette: palettes[value['palette']] ?? AppearancePalette.reference,
    );
  }

  Map<String, String> toJson() => {'mode': mode.name, 'palette': palette.name};

  @override
  bool operator ==(Object other) =>
      other is AppearanceState &&
      mode == other.mode &&
      palette == other.palette;

  @override
  int get hashCode => Object.hash(mode, palette);
}

/// A real persistence boundary; the controller borrows the store and owns no
/// project, drawing, playback, audio, or platform resources.
abstract interface class AppearanceStore {
  Future<AppearanceState> read();
  Future<void> write(AppearanceState value);
}
