import 'package:flutter/services.dart';

/// Presentation keys keep transport wrappers and native diagnostics out of
/// ordinary feedback. The session retains the original exception for diagnosis.
String exportErrorText(Object error) {
  if (error is PlatformException) {
    return switch (error.code) {
      'export_delivery_busy' => 'An export save dialog is already open.',
      'invalid_export_source' =>
        'The temporary export is unavailable. Export again.',
      'invalid_export_destination' =>
        'Choose a destination outside the temporary export.',
      'export_delivery_failed' =>
        'Could not save the export. Choose another destination and try again.',
      'export_delivery_unavailable' => 'File saving is unavailable. Try again.',
      _ => 'Could not complete the export. Try again or choose another format.',
    };
  }
  if (error is UnsupportedError && error.message is String) {
    return error.message as String;
  }
  if (error is FormatException) return error.message;
  return 'Could not complete the export. Try again or choose another format.';
}
