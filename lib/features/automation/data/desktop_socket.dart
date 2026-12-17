import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../domain/editor_grant.dart';

/// The sandbox's Data/tmp is private to the current macOS user. Only a socket
/// name lives on disk. The bearer stays in memory and expires with the grant.
Future<ServerSocket> openDesktopSocket(
  EditorEndpoint endpoint,
  EditorGrant grant, {
  Directory? directory,
}) async {
  final folder =
      directory ??
      Directory(
        '${(await getApplicationSupportDirectory()).parent.parent.parent.path}/tmp',
      );
  final address = InternetAddress(
    '${folder.path}/mbs_${grant.client.name}-$pid-${newGrantSecret().substring(0, 6)}.sock',
    type: InternetAddressType.unix,
  );
  final listener = await ServerSocket.bind(address, 0);
  listener.listen((socket) async {
    try {
      if (grant.active) {
        socket.writeln(
          jsonEncode({
            'port': endpoint.url.port,
            'token': endpoint.token,
            'visual': grant.visual,
            'access': grant.access.name,
          }),
        );
        await socket.flush();
      }
      await socket.close();
    } on SocketException {
      // A client can exit while probing for the current document.
    } finally {
      socket.destroy();
    }
  });
  return listener;
}
