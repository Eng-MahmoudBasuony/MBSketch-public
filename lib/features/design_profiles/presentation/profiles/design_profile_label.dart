import 'package:flutter/widgets.dart';

import '../../../../l10n/app_strings.dart';
import '../../domain/design_profile.dart';

String designProfileLabel(BuildContext context, DesignProfile profile) =>
    profile.hasDefaultLabel ? context.l10n.defaultLabel : profile.name;
