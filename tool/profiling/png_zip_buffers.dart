// Diagnostic only: inspect archive 4.2.0 output ownership with actual QA PNGs.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';

void main(List<String> args) {
  final png = File(args[0]).readAsBytesSync();
  final count = int.parse(args[1]);
  final archive = Archive();
  for (var i = 0; i < count; i++) {
    archive.addFile(
      ArchiveFile(
        'frame_${i.toString().padLeft(6, '0')}.png',
        png.length,
        Uint8List.fromList(png),
      ),
    );
  }
  final before = ProcessInfo.currentRss;
  final clock = Stopwatch()..start();
  final encoded = ZipEncoder().encode(archive);
  final zipUs = clock.elapsedMicroseconds;
  final encodedRss = ProcessInfo.currentRss;
  final typed = encoded as Uint8List;
  clock.reset();
  final copy = Uint8List.fromList(encoded);
  final copyUs = clock.elapsedMicroseconds;
  final copyRss = ProcessInfo.currentRss, peak = ProcessInfo.maxRss;
  var identical = copy.length == typed.length;
  for (var i = 0; i < copy.length && identical; i++) {
    identical = copy[i] == typed[i];
  }
  stdout.writeln(
    jsonEncode({
      'frames': count,
      'pngBytes': png.length * count,
      'zipBytes': encoded.length,
      'encoderBufferCapacity': typed.buffer.lengthInBytes,
      'returnBufferCapacity': copy.buffer.lengthInBytes,
      'beforeZipRss': before,
      'afterZipRss': encodedRss,
      'afterCopyRss': copyRss,
      'maxRss': peak,
      'zipUs': zipUs,
      'copyUs': copyUs,
      'identical': identical,
    }),
  );
}
