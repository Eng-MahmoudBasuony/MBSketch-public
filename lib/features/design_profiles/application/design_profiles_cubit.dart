import 'package:flutter_bloc/flutter_bloc.dart';

import '../domain/design_profile.dart';
import '../infrastructure/design_profiles_store.dart';

class DesignProfilesState {
  DesignProfilesState({
    Iterable<DesignProfile> profiles = const [],
    this.loading = false,
    this.loaded = false,
    this.saving = false,
    this.failed = false,
  }) : profiles = List.unmodifiable(profiles);
  final List<DesignProfile> profiles;
  final bool loading, loaded, saving, failed;
}

/// Owns only catalog state. Applying a snapshot to a document is the host's job.
/// Mutations are disabled until a successful load and published only after an
/// atomic store write, so failures cannot silently discard unread saved work.
class DesignProfilesCubit extends Cubit<DesignProfilesState> {
  DesignProfilesCubit(this.store) : super(DesignProfilesState());
  final DesignProfilesStore store;
  bool _closing = false;
  Future<void>? _pending;
  Future<void> load() async {
    if (_closing || isClosed || state.loading || state.saving) return;
    emit(DesignProfilesState(profiles: state.profiles, loading: true));
    final operation = () async {
      try {
        final profiles = validateDesignCatalog(await store.read());
        if (!_closing && !isClosed) {
          emit(DesignProfilesState(profiles: profiles, loaded: true));
        }
      } catch (_) {
        if (!_closing && !isClosed) {
          emit(DesignProfilesState(profiles: state.profiles, failed: true));
        }
      }
    }();
    _pending = operation;
    await operation;
  }

  Future<bool> save(DesignProfile profile) => _change(
    (profiles) => [
      for (final p in profiles)
        if (p.id != profile.id) p,
      profile,
    ],
  );
  Future<bool> remove(String id) => _change(
    (profiles) => [
      for (final p in profiles)
        if (p.id != id) p,
    ],
  );
  Future<bool> _change(
    List<DesignProfile> Function(List<DesignProfile>) change,
  ) async {
    if (_closing ||
        isClosed ||
        !state.loaded ||
        state.loading ||
        state.saving) {
      return false;
    }
    final previous = state.profiles;
    late final List<DesignProfile> next;
    try {
      next = validateDesignCatalog(change(previous));
    } catch (_) {
      emit(DesignProfilesState(profiles: previous, loaded: true, failed: true));
      return false;
    }
    emit(DesignProfilesState(profiles: previous, loaded: true, saving: true));
    var saved = false;
    final operation = () async {
      try {
        await store.write(next);
        saved = true;
        if (!_closing && !isClosed) {
          emit(DesignProfilesState(profiles: next, loaded: true));
        }
      } catch (_) {
        if (!_closing && !isClosed) {
          emit(
            DesignProfilesState(profiles: previous, loaded: true, failed: true),
          );
        }
      }
    }();
    _pending = operation;
    await operation;
    return saved;
  }

  @override
  Future<void> close() async {
    _closing = true;
    await _pending;
    await super.close();
  }
}
