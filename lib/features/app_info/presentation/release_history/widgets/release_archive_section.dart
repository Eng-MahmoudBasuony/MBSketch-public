import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../domain/release_entry.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import 'release_card.dart';

class ReleaseArchiveSection extends StatelessWidget {
  const ReleaseArchiveSection({super.key, required this.releases});
  final List<ReleaseEntry> releases;

  @override
  Widget build(BuildContext context) => SliverList.builder(
    itemCount: releases.length,
    itemBuilder: (_, index) => ReleaseCard.archived(entry: releases[index]),
  );
}

class ReleaseArchiveHeading extends StatelessWidget {
  const ReleaseArchiveHeading({super.key, required this.historyUnavailable});
  final bool historyUnavailable;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      AppText(
        context.l10n.releaseArchive,
        style: Theme.of(context).textTheme.titleLarge,
      ),
      const SizedBox(height: 8),
      AppText.caption(
        context
            .l10n
            .recordWhatChangedInstallingOlderVersionRequiresSavedBuildSourceRevision,
      ),
      const SizedBox(height: 12),
      if (historyUnavailable) AppText(context.l10n.releaseHistoryUnavailable),
    ],
  );
}
