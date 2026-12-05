import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../domain/release_entry.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import 'release_card.dart';

class CurrentReleaseSection extends StatelessWidget {
  const CurrentReleaseSection({super.key, required this.release});
  final ReleaseEntry? release;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      AppText(
        context.l10n.currentRelease,
        style: Theme.of(context).textTheme.titleLarge,
      ),
      const SizedBox(height: 12),
      switch (release) {
        null => AppText(context.l10n.releaseNotesInstalledBuildUnavailable),
        final entry => ReleaseCard.current(entry: entry),
      },
    ],
  );
}
