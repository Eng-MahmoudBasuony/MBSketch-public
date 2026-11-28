import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

void registerFontLicenses() {
  LicenseRegistry.addLicense(() async* {
    for (final font in const ['JetBrainsMono', 'Kalam']) {
      final licenseText = await rootBundle.loadString(
        'assets/fonts/$font-OFL.txt',
      );

      yield LicenseEntryWithLineBreaks([font], licenseText);
    }
  });
}
