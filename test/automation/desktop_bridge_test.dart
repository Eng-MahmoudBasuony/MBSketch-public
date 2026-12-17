import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/automation/domain/editor_grant.dart';

import 'contracts/desktop_session.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final selected in DesktopClient.values) {
    test(
      '${selected.name} discovers a live grant without clipboard and fails closed after stop',
      () async {
        final session = await DesktopSession.open(
          client: selected,
          visual: false,
        );
        final call = session.call;
        final endpoint = session.endpoint;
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
        await session.socket.close();
        expect((await call('get_editor_context'))['isError'], true);
      },
      skip: !Platform.isMacOS,
    );
  }
}
