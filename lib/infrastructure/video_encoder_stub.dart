import '../domain/mp4_encoding.dart';

import 'dart:typed_data';

import '../engine/timeline.dart';
import 'export_cancellation.dart';

bool get supportsMp4 => false;
Future<Uint8List> encodeMp4(
  ProjectPlan plan,
  Stream<Uint8List> frames,
  void Function(double) progress, {
  ExportCancellation? cancellation,
  Mp4Encoding? encoding,
}) async {
  throw UnsupportedError(
    'MP4 encoding is not implemented for this platform. PNG frame export is available.',
  );
}

bool get supportsProRes => false;
Future<Uint8List> encodeProRes(
  ProjectPlan plan,
  Stream<Uint8List> frames,
  void Function(double) progress, {
  ExportCancellation? cancellation,
}) async {
  throw UnsupportedError(
    'ProRes MOV is available in the desktop/mobile app. Use transparent PNG frames here.',
  );
}
