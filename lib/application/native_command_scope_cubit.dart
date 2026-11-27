import 'package:flutter_bloc/flutter_bloc.dart';

typedef NativeCommandBindings = Map<String, void Function()?>;
typedef RegisterNativeCommandScope = NativeCommandRegistration Function();

abstract interface class NativeCommandRegistration {
  void update(NativeCommandBindings commands);
  void release();
}

class NativeCommandScopeState {
  const NativeCommandScopeState({
    this.active = false,
    this.commands = const {},
  });
  final bool active;
  final NativeCommandBindings commands;
}

/// One app-owned native menu borrows callbacks from its active document route.
/// Registrations own only their lifetime; callbacks disappear before a route's
/// borrowed documents are disposed. Pointer/media frames never update this scope.
class NativeCommandScopeCubit extends Cubit<NativeCommandScopeState> {
  NativeCommandScopeCubit() : super(const NativeCommandScopeState());
  Object? _owner;

  NativeCommandRegistration register() {
    if (isClosed || _owner != null) {
      throw StateError('Native command scope unavailable.');
    }
    final owner = Object();
    _owner = owner;
    emit(const NativeCommandScopeState(active: true));
    return _Registration(this, owner);
  }

  void _update(Object owner, NativeCommandBindings commands) {
    if (isClosed || !identical(owner, _owner)) return;
    if (commands.length == state.commands.length &&
        commands.entries.every(
          (entry) =>
              state.commands.containsKey(entry.key) &&
              state.commands[entry.key] == entry.value,
        )) {
      return;
    }
    emit(
      NativeCommandScopeState(
        active: true,
        commands: Map.unmodifiable(commands),
      ),
    );
  }

  void _release(Object owner) {
    if (isClosed || !identical(owner, _owner)) return;
    _owner = null;
    emit(const NativeCommandScopeState());
  }

  @override
  Future<void> close() {
    _owner = null;
    if (!isClosed) emit(const NativeCommandScopeState());
    return super.close();
  }
}

class _Registration implements NativeCommandRegistration {
  _Registration(this.scope, this.owner);
  final NativeCommandScopeCubit scope;
  final Object owner;
  bool _released = false;
  @override
  void update(NativeCommandBindings commands) {
    if (!_released) scope._update(owner, commands);
  }

  @override
  void release() {
    if (_released) return;
    _released = true;
    scope._release(owner);
  }
}
