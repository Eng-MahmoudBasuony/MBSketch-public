import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/export_session/presentation/export/export_error_text.dart';
import 'package:mbsketch/l10n/app_strings.dart';

void main() {
  for (final code in [
    'export_delivery_busy',
    'invalid_export_source',
    'invalid_export_destination',
    'export_delivery_failed',
    'export_delivery_unavailable',
    'unrecognized_transport_error',
  ]) {
    test(
      'native export $code has actionable bilingual feedback without diagnostics',
      () {
        final error = PlatformException(
          code: code,
          message: 'native technical diagnostic',
          details: '/private/temporary/source',
        );
        final text = exportErrorText(error);
        expect(text, isNot(contains(code)));
        expect(text, isNot(contains('diagnostic')));
        expect(text, isNot(contains('/private')));
        expect(arabicStrings[text], isNotNull);
      },
    );
  }
  test(
    'format guidance remains meaningful and unexpected failures stay bounded',
    () {
      expect(
        exportErrorText(UnsupportedError('Choose PNG frames.')),
        'Choose PNG frames.',
      );
      expect(
        exportErrorText(const FormatException('Invalid timing.')),
        'Invalid timing.',
      );
      expect(
        exportErrorText(StateError('encoder failed with a large native trace')),
        isNot(contains('trace')),
      );
    },
  );
}
