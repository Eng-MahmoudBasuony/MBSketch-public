import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../app/di/design_profiles_dependencies.dart';
import '../../../../core/generation/domain/studio_design.dart';
import '../../domain/contracts/design_profiles_store.dart';
import '../../domain/design_profile.dart';
import 'design_profiles_dialog.dart';

Future<DesignProfile?> showDesignProfiles(
  BuildContext context,
  StudioDesign design, {
  DesignProfilesStore? store,
}) async {
  final catalog = await createProfileCatalog(store);
  if (!context.mounted) {
    await catalog.close();
    return null;
  }
  final loading = catalog.load();
  final defaultProfile = readBundledProfile();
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
    try {
      await loading;
    } finally {
      await catalog.close();
    }
  }
}
