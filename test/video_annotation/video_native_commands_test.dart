import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/app/lifecycle/native_command_scope_cubit.dart';
import 'package:mbsketch/features/video_annotation/presentation/workspace/video_native_commands.dart';
import 'package:mbsketch/features/video_annotation/domain/sessions/video_document_cubit.dart';

import 'video_workspace_files_test.dart' show readyFiles;
import 'video_document_test.dart' as fixture;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('native commands address only their active document and release borrowed scope', () async {
    final (importer, files, _) = await readyFiles();
    final scope = NativeCommandScopeCubit();
    final primary = VideoDocumentCubit(fixture.document());
    final primaryDocument = primary.state.document;
    var busy = false, closed = 0;
    final commands = VideoNativeCommands(
      registration: scope.register(),
      importer: importer,
      files: files,
      busy: () => busy,
      onClose: () => closed++,
    );
    final document = importer.state.workspace!.document;
    final original = document.state.document;
    expect(scope.state.commands['Save Project'], isNotNull);
    expect(scope.state.commands['Undo'], isNull);
    document.commit(original.copyWith(title: 'Edited video'));
    await Future<void>.delayed(Duration.zero);
    scope.state.commands['Undo']!();
    expect(document.state.document, same(original));
    await Future<void>.delayed(Duration.zero);
    scope.state.commands['Redo']!();
    expect(document.state.document.title, 'Edited video');
    expect(primary.state.document, same(primaryDocument));
    expect(primary.state.canUndo, isFalse);
    busy = true;
    commands.refresh();
    expect(scope.state.commands['Save Project'], isNull);
    expect(scope.state.commands['Undo'], isNull);
    scope.state.commands['Close Project']!();
    expect(closed, 1);
    await commands.close();
    expect(scope.state.active, isFalse);
    expect(document.isClosed, isFalse);
    expect(files.isClosed, isFalse);
    final next = scope.register();
    final unchanged = scope.state;
    document.commit(document.state.document.copyWith(title: 'Later edit'));
    await Future<void>.delayed(Duration.zero);
    expect(scope.state, same(unchanged));
    next.release();
    await scope.close();
    await primary.close();
    await files.close();
    await importer.close();
  });
}
