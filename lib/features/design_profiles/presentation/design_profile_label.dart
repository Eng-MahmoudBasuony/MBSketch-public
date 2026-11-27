import 'package:flutter/widgets.dart';

import '../../../l10n/app_strings.dart';
import '../domain/design_profile.dart';
import '../infrastructure/default_design_profile.dart';

String designProfileLabel(BuildContext context, DesignProfile profile) =>
    profile.id == defaultDesignProfileId &&
        profile.name == defaultDesignProfileName
    ? context.tr(defaultDesignProfileName)
    : profile.name;
