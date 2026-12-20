import 'dart:convert';

import 'package:mbsketch/features/automation/domain/tracing/trace_part.dart';

import 'package:mbsketch/features/automation/domain/narration/narration_services.dart';

import 'package:mbsketch/features/scene_sync/domain/contracts/speech_engine.dart';

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/automation/data/desktop_socket.dart';
import 'package:mbsketch/features/automation/data/endpoint_io.dart';
import 'package:mbsketch/features/automation/domain/editor_edits.dart';
import 'package:mbsketch/features/automation/domain/editor_grant.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';

class DesktopSession {
  DesktopSession._(
    this.folder,
    this.editor,
    this.grant,
    this.endpoint,
    this.socket,
  );

  final Directory folder;
  final EditorCubit editor;
  final EditorGrant grant;
  final LocalEditorEndpoint endpoint;
  final ServerSocket socket;

  static Future<DesktopSession> open({
    DesktopClient client = DesktopClient.codex,
    EditAccess access = EditAccess.readOnly,
    bool visual = true,
    DoodleProject? project,
    Directory? socketDirectory,
    SpeechTimingEngine Function()? speech,
    VisualMatcher? match,
    SeparateObjects? separate,
  }) async {
    final folder = socketDirectory ?? await Directory('/tmp').createTemp('mbs');
    if (socketDirectory == null) {
      addTearDown(() => folder.delete(recursive: true));
    }
    final store = ArtworkStore();
    addTearDown(store.dispose);
    final editor = EditorCubit(store, project: project);
    addTearDown(editor.close);
    final grant = EditorGrant(
      editor,
      client: client,
      narration: NarrationServices(
        speech: speech,
        match: match,
        separate: separate,
      ),
      visual: visual,
      access: access,
      onReview: (_) {},
    );
    addTearDown(grant.revoke);
    final endpoint = await LocalEditorEndpoint.bind(grant);
    addTearDown(endpoint.close);
    final socket = await openDesktopSocket(endpoint, grant, directory: folder);
    addTearDown(socket.close);
    await editor.rebuild();
    expect(editor.state.error, isNull);
    return DesktopSession._(folder, editor, grant, endpoint, socket);
  }

  Future<Map> call(String name, {Map args = const {}, DesktopClient? client}) =>
      _request(
        'tools/call',
        params: {'name': name, 'arguments': args},
        client: client,
      );

  Future<List> catalog({required bool fromEditor}) async {
    final result = await _request('tools/list', fromEditor: fromEditor);
    return result['tools'] as List;
  }

  // Use the production transport and a private discovery directory, never
  // the installed adapter or any open document in the user's desktop session.
  Future<Map> _request(
    String method, {
    Map params = const {},
    DesktopClient? client,
    bool fromEditor = false,
  }) async {
    final process = await Process.start('/usr/bin/python3', [
      '-I',
      '-B',
      '-c',
      '''
import sys, pathlib, json
sys.path.insert(0, "tool/mcp")
import mbsketch as bridge
transport = bridge.EditorTransport(sys.argv[2], pathlib.Path(sys.argv[1]))
${fromEditor ? _editorRequest : 'bridge.main(transport)'}
''',
      folder.path,
      (client ?? grant.client).name,
    ]);
    final output = utf8.decoder.bind(process.stdout).join();
    final errors = utf8.decoder.bind(process.stderr).join();
    process.stdin.writeln(
      jsonEncode({
        'jsonrpc': '2.0',
        'id': 2,
        'method': method,
        'params': params,
      }),
    );
    await process.stdin.close();
    expect(await process.exitCode, 0, reason: await errors);
    final response = await output;
    expect(response.contains(endpoint.token), isFalse);
    final message = jsonDecode(response) as Map;
    expect(message['id'], 2);
    expect(message['error'], isNull);
    return message['result'] as Map;
  }

  static const _editorRequest = '''
grant = transport.discover()
session = transport.initialize(grant)
_, result = transport.post(grant, json.loads(input()), session)
print(json.dumps(result))
''';
}
