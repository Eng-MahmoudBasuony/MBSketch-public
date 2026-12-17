import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/automation/data/desktop_socket.dart';
import 'package:mbsketch/features/automation/data/endpoint_io.dart';
import 'package:mbsketch/features/automation/domain/editor_grant.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final selected in DesktopClient.values) {
    test(
      '${selected.name} discovers a live grant without clipboard and fails closed after stop',
      () async {
        final folder = await Directory('/tmp').createTemp('mbs');
        final store = ArtworkStore();
        final editor = EditorCubit(store);
        final grant = EditorGrant(editor, client: selected);
        final endpoint = await LocalEditorEndpoint.bind(grant);
        final socket = await openDesktopSocket(
          endpoint,
          grant,
          directory: folder,
        );
        addTearDown(() async {
          await socket.close();
          await endpoint.close();
          await editor.close();
          store.dispose();
          await folder.delete(recursive: true);
        });
        Future<Map> call(String name, {DesktopClient? client}) async {
          final process = await Process.start('/usr/bin/python3', [
            '-I',
            '-B',
            '-c',
            'import sys,pathlib; sys.path.insert(0,"tool/mcp"); import mbsketch; mbsketch.DIRECTORY=pathlib.Path(sys.argv[1]); mbsketch.CLIENT=sys.argv[2]; mbsketch.main()',
            folder.path,
            (client ?? selected).name,
          ]);
          process.stdin.writeln(
            jsonEncode({
              'jsonrpc': '2.0',
              'id': 1,
              'method': 'tools/call',
              'params': {'name': name},
            }),
          );
          await process.stdin.close();
          final result = await utf8.decoder.bind(process.stdout).join();
          expect(await process.exitCode, 0);
          expect(result.contains(endpoint.token), false);
          return jsonDecode(result)['result'] as Map;
        }

        await editor.rebuild();
        for (final other in DesktopClient.values.where((c) => c != selected)) {
          expect(
            (await call('get_editor_context', client: other))['isError'],
            true,
          );
        }
        final read = endpoint.reads.first;
        expect(
          (await call('get_editor_context'))['structuredContent'],
          isNotNull,
        );
        await read.timeout(const Duration(seconds: 2));
        expect((await call('get_scene'))['isError'], true);
        await endpoint.close();
        expect((await call('get_editor_context'))['isError'], true);
        await socket.close();
        expect((await call('get_editor_context'))['isError'], true);
      },
      skip: !Platform.isMacOS,
    );
  }
}
