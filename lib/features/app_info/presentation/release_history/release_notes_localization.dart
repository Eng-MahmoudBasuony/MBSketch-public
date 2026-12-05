import 'package:flutter/widgets.dart';

import '../../domain/release_entry.dart';

/// Catalog content is bilingual data, distinct from ARB-authored UI labels.
extension ReleaseNotesLocalization on ReleaseEntry {
  List<String> changesForLocale(Locale locale) => switch (locale.languageCode) {
    'ar' => arabic,
    _ => english,
  };
}
