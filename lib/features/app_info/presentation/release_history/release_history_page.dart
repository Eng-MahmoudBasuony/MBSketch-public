import 'package:flutter/material.dart';

import '../../../../l10n/app_strings.dart';
import '../../domain/app_info_snapshot.dart';
import '../widgets/app_identity_header.dart';
import '../widgets/app_info_layout.dart';
import 'widgets/current_release_section.dart';
import 'widgets/release_archive_section.dart';

class ReleaseHistoryPage extends StatelessWidget {
  const ReleaseHistoryPage({super.key, required this.info});
  final AppInfoSnapshot info;

  @override
  Widget build(BuildContext context) => AppInfoLayout(
    title: context.l10n.whatSNew,
    slivers: [
      SliverList.list(
        children: [
          AppIdentityHeader(installedVersion: info.installed),
          const SizedBox(height: 24),
          CurrentReleaseSection(release: info.currentRelease),
          const SizedBox(height: 24),
          ReleaseArchiveHeading(historyUnavailable: info.historyUnavailable),
        ],
      ),
      ReleaseArchiveSection(releases: info.archive),
      const SliverToBoxAdapter(child: SizedBox(height: 24)),
    ],
  );
}
