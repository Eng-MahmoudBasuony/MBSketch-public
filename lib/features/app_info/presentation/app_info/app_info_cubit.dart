import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/app_info_snapshot.dart';
import '../../domain/use_cases/load_app_info.dart';

part 'app_info_state.dart';

/// Owns one load session; views receive its immutable prepared result.
class AppInfoCubit extends Cubit<AppInfoState> {
  AppInfoCubit(this._load) : super(const AppInfoIdle());
  final LoadAppInfo _load;
  Future<AppInfoSnapshot>? _pending;

  Future<AppInfoSnapshot> load() {
    if (isClosed) return Future.error(StateError('App info session is closed'));
    final pending = _pending;
    if (pending != null) return pending;
    final result = Completer<AppInfoSnapshot>();
    _pending = result.future;
    emit(const AppInfoLoading());
    unawaited(_completeLoad(result));
    return result.future;
  }

  Future<void> _completeLoad(Completer<AppInfoSnapshot> result) async {
    try {
      final info = await _load();
      if (!isClosed) emit(AppInfoReady(info));
      result.complete(info);
    } catch (error, stack) {
      if (!isClosed) emit(AppInfoLoadFailed(error));
      result.completeError(error, stack);
    } finally {
      _pending = null;
    }
  }
}
