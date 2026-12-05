import 'package:flutter/material.dart';

import '../../../../l10n/app_strings.dart';
import '../../domain/app_info_snapshot.dart';
import '../../domain/app_version.dart';
import '../../../design_system/presentation/typography/app_text.dart';

class InstalledVersionBadges extends StatelessWidget {
  const InstalledVersionBadges({super.key, required this.status});
  final InstalledVersionStatus status;

  @override
  Widget build(BuildContext context) => switch (status) {
    InstalledVersionAvailable(:final version) => VersionBadges(
      version: version,
    ),
    InstalledVersionUnavailable() => Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [AppText(context.l10n.versionInformationUnavailable)],
    ),
  };
}

class VersionBadges extends StatelessWidget {
  const VersionBadges({super.key, required this.version});
  final AppVersion version;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      Chip(
        avatar: const Icon(Icons.verified_outlined, size: 18),
        label: AppText('${context.l10n.version} ${version.version}'),
      ),
      if (version.buildNumber.isNotEmpty)
        Chip(label: AppText('${context.l10n.build} ${version.buildNumber}')),
    ],
  );
}
