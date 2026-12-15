part of 'studio_cubit.dart';

/// Owns account events and ordered model preferences, independent of draft writes.
final class _StudioAccountSession {
  _StudioAccountSession({
    required this.ai,
    required this.preferences,
    required this.read,
    required this.emit,
  }) {
    _accountSubscription = ai.accountChanges.listen((success) {
      if (_disposing) return;
      if (success) {
        unawaited(connect());
      } else {
        emit(
          state.copyWith(
            loginPending: false,
            message: 'Sign-in failed. Please try again.',
          ),
        );
      }
    });
  }
  final StudioPreferences? preferences;

  late final StreamSubscription<bool> _accountSubscription;
  final Map<String, String> _choices = {};
  Future<void> _preferenceWrite = Future.value();

  final StudioAi ai;
  final StudioState Function() read;
  final void Function(StudioState) emit;
  StudioState get state => read();
  bool _disposing = false;
  int _accountRevision = 0;
  Future<void> loadChoices() async {
    try {
      _choices.addAll(await preferences?.read() ?? {});
    } catch (_) {
      /* Defaults remain usable. */
    }
  }

  String _effortFor(StudioConnection connection, String model) {
    final supported = connection.efforts[model] ?? const <String>[];
    final saved = _choices['effort:$model'];
    if (supported.contains(saved)) return saved!;
    final recommended = connection.defaultEfforts[model];
    return supported.contains(recommended)
        ? recommended!
        : supported.firstOrNull ?? '';
  }

  Future<void> connect() async {
    if (_disposing) return;
    final revision = ++_accountRevision;
    emit(state.copyWith(connecting: true));
    try {
      final connection = await ai.connect();
      if (_disposing || revision != _accountRevision) return;
      final preferred = _choices['model'] ?? state.model;
      final model = connection.models.contains(preferred)
          ? preferred
          : connection.model;
      emit(
        state.copyWith(
          connection: connection,
          model: model,
          effort: _effortFor(connection, model),
          connecting: false,
          loginPending: connection.signedIn ? false : state.loginPending,
          message: connection.signedIn
              ? 'Signed in successfully.'
              : 'Sign in with ChatGPT',
        ),
      );
    } catch (e) {
      if (!_disposing && revision == _accountRevision) {
        emit(
          state.copyWith(connecting: false, message: studioFailureMessage(e)),
        );
      }
    }
  }

  Future<void> login() async {
    if (state.busy || state.loginPending || _disposing) return;
    emit(
      state.copyWith(
        loginPending: true,
        message: 'Finish signing in in your browser. This page updates automatically.',
      ),
    );
    try {
      await ai.login();
    } catch (e) {
      if (!_disposing) {
        emit(
          state.copyWith(loginPending: false, message: studioFailureMessage(e)),
        );
      }
    }
  }

  Future<void> logout(bool Function() current) async {
    ++_accountRevision;
    await ai.logout();
    if (current()) {
      ++_accountRevision;
      emit(
        state.copyWith(
          connection: const StudioConnection(),
          model: '',
          effort: '',
          connecting: false,
          loginPending: false,
          message: 'Signed out. Your saved work is still available.',
        ),
      );
    }
  }

  void _saveChoices() {
    final snapshot = Map<String, String>.of(_choices);
    _preferenceWrite = _preferenceWrite
        .then((_) async {
          await preferences?.write(snapshot);
        })
        .catchError((Object _) {
          if (!_disposing) {
            emit(
              state.copyWith(
                message: 'Could not save model preferences. Your current selection still works.',
              ),
            );
          }
        });
  }

  void selectModel(String model) {
    if (_disposing) return;
    if (!state.busy && state.connection.models.contains(model)) {
      _choices['model'] = model;
      emit(
        state.copyWith(
          model: model,
          effort: _effortFor(state.connection, model),
        ),
      );
      _saveChoices();
    }
  }

  void selectEffort(String effort) {
    if (_disposing) return;
    if (!state.busy &&
        (state.connection.efforts[state.model] ?? []).contains(effort)) {
      _choices['effort:${state.model}'] = effort;
      emit(state.copyWith(effort: effort));
      _saveChoices();
    }
  }

  Future<void> close() async {
    _disposing = true;
    ++_accountRevision;
    await _accountSubscription.cancel();
    await ai.close();
    await _preferenceWrite;
  }
}
