import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/generation/domain/studio_design.dart';
import 'domain/design_profile.dart';
import 'data/design_profiles_store.dart';
import 'data/default_design_profile.dart';
import 'presentation/profiles/design_profiles_cubit.dart';
import 'presentation/profiles/design_profiles_dialog.dart';

Future<DesignProfile?> showDesignProfiles(
  BuildContext context,
  StudioDesign design, {
  DesignProfilesStore? store,
}) async {
  final catalog = DesignProfilesCubit(
    store ?? await createDesignProfilesStore(),
  );
  if (!context.mounted) {
    await catalog.close();
    return null;
  }
  final loading = catalog.load();
  final defaultProfile = loadDefaultDesignProfile();
  unawaited(defaultProfile.then<void>((_) {}, onError: (Object _) {}));
  try {
    return await showDialog<DesignProfile>(
      context: context,
      builder: (_) => DesignProfilesDialog(
        catalog: catalog,
        design: design,
        defaultProfile: defaultProfile,
      ),
    );
  } finally {
    await loading;
    await catalog.close();
  }
}
