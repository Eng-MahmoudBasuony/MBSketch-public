import 'package:flutter/widgets.dart';

import '../../../../design_system/presentation/typography/app_text.dart';
import '../../../domain/studio_document.dart';

/// The two names are part of the artwork data, not static UI labels.
class StudioElementName extends StatelessWidget {
  const StudioElementName(this.element, {super.key});
  final StudioElement element;

  @override
  Widget build(BuildContext context) {
    final language = Localizations.localeOf(context).languageCode;
    return AppText(language == 'ar' ? element.nameAr : element.name);
  }
}
