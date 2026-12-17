import 'package:flutter/material.dart';

import '../../../../core/document/domain/project.dart';
import '../../../../l10n/app_strings.dart';
import '../../../design_system/presentation/layout/touch_target_scope.dart';
import '../../../design_system/presentation/buttons/app_button.dart';
import '../../../design_system/presentation/images/app_image.dart';
import '../../../design_system/presentation/typography/app_text.dart';
import '../../../project_files/presentation/recent_projects/recent_projects_cubit.dart';
import '../../../startup/domain/startup_assets.dart';
import 'widgets/home_brand.dart';
import 'widgets/recent_projects.dart';

part 'widgets/recovery_banner.dart';
part 'widgets/project_start_actions.dart';
part 'widgets/welcome_header.dart';

abstract final class HomeLayout {
  static const maxWidth = 1440.0;
  static const wide = 860.0;
  static const padding = 32.0;
  static const gap = 24.0;
  static const boardAsset = 'assets/branding/welcome-board.png';
}

/// Warm the same providers used by the landing widgets before their handoff.
/// The framework owns these cached images; the opening painter retains its
/// separately owned handles until its existing final-frame disposal gate.
Future<void> precacheHomeArtwork(BuildContext context) => Future.wait([
  for (final asset in [
    HomeLayout.boardAsset,
    StartupAssets.paper,
    StartupAssets.logo,
    StartupAssets.stroke,
    StartupAssets.pencil,
  ])
    precacheImage(AssetImage(asset), context),
]);

class HomePage extends StatelessWidget {
  const HomePage({
    super.key,
    required this.recentProjects,
    required this.onNew,
    required this.onOpen,
    required this.onOpenRecent,
    required this.onReveal,
    required this.onRecover,
    this.onVideo,
    this.recovery,
    this.canReveal = false,
    this.busy = false,
    this.referenceBackground = true,
    this.resolvePreview,
    this.previewRevision,
  });
  final RecentProjectsCubit recentProjects;
  final VoidCallback onNew, onOpen, onRecover;
  final VoidCallback? onVideo;
  final Future<void> Function(DoodleProject) onOpenRecent;
  final Future<void> Function(String) onReveal;
  final DoodleProject? recovery;
  final bool canReveal, busy, referenceBackground;
  final Future<DoodleProject> Function(DoodleProject)? resolvePreview;
  final Future<String> Function(DoodleProject)? previewRevision;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final padding = box.maxWidth < HomeLayout.wide
          ? 20.0
          : HomeLayout.padding;
      return Stack(
        children: [
          if (referenceBackground &&
              Theme.of(context).brightness == Brightness.dark)
            Positioned.fill(
              child: AppImage.asset(
                'assets/startup/paper.png',
                fit: BoxFit.cover,
                excludeFromSemantics: true,
              ),
            ),
          Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: HomeLayout.maxWidth),
              child: ListView(
                padding: EdgeInsets.all(padding),
                children: [
                  WelcomeHeader(
                    onNew: busy ? null : onNew,
                    onOpen: busy ? null : onOpen,
                    onVideo: onVideo,
                    videoEnabled: !busy,
                  ),
                  if (recovery != null) ...[
                    const SizedBox(height: HomeLayout.gap),
                    RecoveryBanner(
                      project: recovery!,
                      onRecover: busy ? null : onRecover,
                    ),
                  ],
                  const SizedBox(height: HomeLayout.gap),
                  RecentProjects(
                    cubit: recentProjects,
                    onOpen: onOpenRecent,
                    onReveal: onReveal,
                    canReveal: canReveal,
                    visualCards: true,
                    resolvePreview: resolvePreview,
                    previewRevision: previewRevision,
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    },
  );
}
