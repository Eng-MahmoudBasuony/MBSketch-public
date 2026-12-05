import 'package:flutter/material.dart';

import 'generated/app_localizations.dart';
import 'generated/legacy_message_adapter.dart';

export 'generated/app_localizations.dart';
export 'generated/app_string.dart';

extension AppLocalizationContext on BuildContext {
  /// Tests and small embedded surfaces may install only Material delegates.
  /// Keep their locale behavior without requiring another localization scope.
  AppLocalizations get l10n {
    final delegated = AppLocalizations.of(this);
    if (delegated != null) return delegated;
    final locale = Localizations.maybeLocaleOf(this) ?? const Locale('en');
    return lookupAppLocalizations(
      Locale(locale.languageCode == 'ar' ? 'ar' : 'en'),
    );
  }

  /// Existing application/status/asset/presentation label compatibility only.
  /// UI resolves typed generated properties before passing text to AppText.
  String localizeMessage(
    String message, [
    Map<String, Object> arguments = const {},
  ]) => localizeLegacyMessage(l10n, message, arguments);
}
