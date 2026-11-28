import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/infrastructure/font_licenses.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    LicenseRegistry.reset();
    rootBundle.clear();
  });

  tearDown(() {
    binding.defaultBinaryMessenger.setMockMessageHandler(
      'flutter/assets',
      null,
    );
    LicenseRegistry.reset();
    rootBundle.clear();
  });

  test(
    'registration defers asset reads and preserves font licenses and order',
    () async {
      final reads = <String>[];
      final messenger = binding.defaultBinaryMessenger;
      messenger.setMockMessageHandler('flutter/assets', (message) {
        reads.add(
          utf8.decode(
            message!.buffer.asUint8List(
              message.offsetInBytes,
              message.lengthInBytes,
            ),
          ),
        );
        return messenger.delegate.send('flutter/assets', message);
      });
      const existing = LicenseEntryWithLineBreaks([
        'existing',
      ], 'Existing license');
      LicenseRegistry.addLicense(() async* {
        yield existing;
      });

      registerFontLicenses();
      final stream = LicenseRegistry.licenses;
      expect(reads, isEmpty);

      final entries = await stream.toList();
      expect(entries, hasLength(3));
      expect(entries.first, same(existing));
      expect(entries.map((entry) => entry.packages.single), [
        'existing',
        'JetBrainsMono',
        'Kalam',
      ]);
      expect(reads, [
        'assets/fonts/JetBrainsMono-OFL.txt',
        'assets/fonts/Kalam-OFL.txt',
      ]);
      for (final entry in entries.skip(1)) {
        final font = entry.packages.single;
        final source = await rootBundle.loadString(
          'assets/fonts/$font-OFL.txt',
        );
        final expected = LicenseEntryWithLineBreaks([font], source);
        expect(
          entry.paragraphs.map(
            (paragraph) => (paragraph.text, paragraph.indent),
          ),
          expected.paragraphs.map(
            (paragraph) => (paragraph.text, paragraph.indent),
          ),
        );
      }
    },
  );
}
