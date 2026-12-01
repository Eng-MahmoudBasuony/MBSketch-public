import 'dart:async';

import 'package:flutter/services.dart';

import '../../../../core/document/domain/project_json_values.dart';
import '../../../../core/rendering/paint_writing.dart';
import '../../application/ports/reference_writing_recognizer.dart';

/// Each converter owns this adapter's requests, never another session's work.
class NativeReferenceWritingRecognizer implements ReferenceWritingRecognizer {
  NativeReferenceWritingRecognizer({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel('mbsketch/reference-writing');
  final MethodChannel _channel;
  final _active = <String>{};
  int _epoch = 0;
  static const recognitionTimeout = Duration(seconds: 30);
  // Match the native bridge's bounded optional capability. Larger approved
  // artwork retains legacy conversion instead of becoming newly unsupported.
  static const maximumPngBytes = 32 * 1024 * 1024;

  @override
  Future<List<PaintWritingLine>> recognize(Uint8List sourcePng) async {
    if (sourcePng.length > maximumPngBytes) return const [];
    final id = newId(), epoch = _epoch;
    _active.add(id);
    try {
      final result = await _channel
          .invokeMethod<Object?>('recognize', {'id': id, 'png': sourcePng})
          .timeout(
            recognitionTimeout,
            onTimeout: () async {
              await _cancel(id);
              throw TimeoutException(
                'Reference writing recognition',
                recognitionTimeout,
              );
            },
          );
      if (epoch != _epoch) throw StateError('Recognition cancelled');
      return paintWritingFromRecognition(result);
    } on MissingPluginException {
      // CLI conversion and platforms without this optional native capability
      // retain legacy geometry. Runtime recognition failures are not hidden.
      if (epoch != _epoch) throw StateError('Recognition cancelled');
      return const [];
    } finally {
      _active.remove(id);
    }
  }

  @override
  Future<void> cancel() async {
    _epoch++;
    await Future.wait([for (final id in _active.toList()) _cancel(id)]);
  }

  Future<void> _cancel(String id) async {
    try {
      await _channel.invokeMethod<void>('cancel', {'id': id});
    } on MissingPluginException {
      // No native work exists when the capability is unavailable.
    }
  }
}
