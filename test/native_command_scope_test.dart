import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/app/lifecycle/native_command_scope_cubit.dart';

void main() {
  test('active command registration is immutable, stable and released without disposing clients', () async {
    final scope = NativeCommandScopeCubit();
    var invoked = 0;
    void undo() => invoked++;
    final registration = scope.register();
    final commands = <String, void Function()?>{'Undo': undo, 'Redo': null};
    registration.update(commands);
    final state = scope.state;
    commands.clear();
    scope.state.commands['Undo']!();
    expect(invoked, 1);
    expect(() => scope.state.commands.clear(), throwsUnsupportedError);
    registration.update({'Undo': undo, 'Redo': null});
    expect(scope.state, same(state));
    expect(() => scope.register(), throwsStateError);
    registration.release();
    expect(scope.state.active, isFalse);
    final next = scope.register();
    registration.update({'Undo': undo});
    registration.release();
    expect(scope.state.active, isTrue);
    expect(scope.state.commands, isEmpty);
    next.update({'Undo': undo});
    await scope.close();
    expect(scope.state.commands, isEmpty);
    next.release();
    next.update({'Undo': undo});
    expect(() => scope.register(), throwsStateError);
  });
}
