import 'package:flutter/material.dart';

import '../../../../l10n/app_strings.dart';
import '../../domain/app_info_snapshot.dart';
import '../../../design_system/presentation/typography/app_text.dart';
import '../widgets/app_identity_header.dart';
import '../widgets/app_info_layout.dart';
import 'widgets/app_info_actions.dart';

/// About content renders a prepared snapshot; loading and routing have owners.
class AppInfoPage extends StatelessWidget {
  const AppInfoPage({super.key, required this.info});
  final AppInfoSnapshot info;

  @override
  Widget build(BuildContext context) => AppInfoLayout(
    title: context.l10n.aboutMbsketch,
    slivers: [
      SliverList.list(
        children: [
          AppIdentityHeader(installedVersion: info.installed),
          const SizedBox(height: 24),
          AppText(
            context.l10n.workspaceVisualStorytelling,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          AppText(
            context
                .l10n
                .createWhiteboardAnimationsDrawingsTextScenesAudioPreviewStoryExportItOne,
          ),
          const SizedBox(height: 24),
          AppInfoActions(info: info),
          const SizedBox(height: 24),
        ],
      ),
    ],
  );
}
