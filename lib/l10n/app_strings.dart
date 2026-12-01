import 'package:flutter/material.dart';

import 'generated/app_localizations.dart';
import 'generated/app_string.dart';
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
  /// New static UI uses typed generated properties or [AppString].
  String localizeMessage(
    String message, [
    Map<String, Object> arguments = const {},
  ]) => localizeLegacyMessage(l10n, message, arguments);
}

/// Const-friendly static interface text. User-authored content uses Text.
class LText extends StatelessWidget {
  const LText(
    AppString value, {
    super.key,
    this.style,
    this.textAlign,
    this.maxLines,
    this.overflow,
    this.softWrap,
  }) : data = value,
       _existingMessage = null;

  /// Explicit boundary for existing dynamic application/asset/status labels.
  const LText.message(
    String message, {
    super.key,
    this.style,
    this.textAlign,
    this.maxLines,
    this.overflow,
    this.softWrap,
  }) : data = null,
       _existingMessage = message;

  final AppString? data;
  final String? _existingMessage;
  final TextStyle? style;
  final TextAlign? textAlign;
  final int? maxLines;
  final TextOverflow? overflow;
  final bool? softWrap;

  @override
  Widget build(BuildContext context) => Text(
    data?.resolve(context.l10n) ?? context.localizeMessage(_existingMessage!),
    style: style,
    textAlign: textAlign,
    maxLines: maxLines,
    overflow: overflow,
    softWrap: softWrap,
  );
}
