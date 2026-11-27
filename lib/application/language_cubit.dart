import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

abstract interface class LanguageStore {
  Future<String?> read();
  Future<void> write(String code);
}

class PreferencesLanguageStore implements LanguageStore {
  final _prefs = SharedPreferencesAsync();
  static const key = 'mbsketch.language';
  @override
  Future<String?> read() => _prefs.getString(key);
  @override
  Future<void> write(String code) => _prefs.setString(key, code);
}

class LanguageState {
  const LanguageState({this.code = 'en'});
  final String code;
  LanguageState copyWith({String? code}) =>
      LanguageState(code: code ?? this.code);
}

class LanguageCubit extends Cubit<LanguageState> {
  LanguageCubit(this.store) : super(const LanguageState());
  final LanguageStore store;
  Future<void> _pending = Future.value();
  int _revision = 0;
  Future<void> load() async {
    final revision = _revision;
    try {
      final code = await store.read();
      if (!isClosed && revision == _revision && ['en', 'ar'].contains(code)) {
        emit(state.copyWith(code: code));
      }
    } catch (_) {
      /* Keep the working default when preferences cannot be read. */
    }
  }

  Future<void> setLanguage(String code) {
    if (!['en', 'ar'].contains(code)) {
      return Future.error(ArgumentError.value(code));
    }
    _revision++;
    final task = _pending.then((_) async {
      if (isClosed) return;
      await store.write(code);
      if (!isClosed) emit(state.copyWith(code: code));
    });
    _pending = task.catchError((Object _) {});
    return task;
  }
}
