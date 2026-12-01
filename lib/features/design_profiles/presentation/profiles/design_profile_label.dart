import 'package:flutter/widgets.dart';

import '../../../../l10n/app_strings.dart';
import '../../domain/design_profile.dart';
import '../../data/default_design_profile.dart';

String designProfileLabel(BuildContext context, DesignProfile profile) =>
    profile.id == defaultDesignProfileId &&
        profile.name == defaultDesignProfileName
    ? context.localizeMessage(defaultDesignProfileName)
    : profile.name;
