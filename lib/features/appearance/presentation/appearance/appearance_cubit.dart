import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/appearance_store.dart';

export '../../domain/appearance_store.dart';

class AppearanceCubit extends Cubit<AppearanceState> {
  AppearanceCubit(
    this.store, {
    AppearanceState initialState = const AppearanceState(),
  }) : super(initialState);

  final AppearanceStore store;
  Future<bool> _pending = Future.value(true);
  bool _closing = false;

  Future<bool> setMode(ThemeMode mode) => _update(state.copyWith(mode: mode));
  Future<bool> setPalette(AppearancePalette palette) =>
      _update(state.copyWith(palette: palette));

  Future<bool> _update(AppearanceState next) {
    if (_closing || isClosed) return Future.value(false);
    // Even selecting the current default is an explicit saved preference.
    // Queue snapshots in intent order; never retry an older intent later.
    if (next != state) emit(next);
    return _enqueue(next);
  }

  Future<bool> _enqueue(AppearanceState snapshot) {
    return _pending = _pending.then((_) async {
      try {
        await store.write(snapshot);
        return true;
      } catch (_) {
        // Persistence is optional to using the editor. Keep the in-session
        // choice, expose failure to the caller, and allow subsequent writes.
        return false;
      }
    });
  }

  @override
  Future<void> close() async {
    _closing = true;
    await _pending;
    await super.close();
  }
}
