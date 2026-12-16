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

class WelcomeHeader extends StatelessWidget {
  const WelcomeHeader({
    super.key,
    required this.onNew,
    required this.onOpen,
    this.onVideo,
    this.videoEnabled = true,
  });
  final VoidCallback? onNew, onOpen;
  final VoidCallback? onVideo;
  final bool videoEnabled;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final wide = box.maxWidth >= HomeLayout.wide;
      // Consume the marker into styled spans before rendering the slogan.
      const highlightMarker = '\uFFFC';
      final welcome = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: HomeBrand(),
          ),
          const SizedBox(height: 16),
          AppText.rich(
            TextSpan(
              children: context.l10n
                  .ideas(highlightMarker)
                  .split(highlightMarker)
                  .asMap()
                  .entries
                  .expand(
                    (part) => <InlineSpan>[
                      if (part.key > 0)
                        TextSpan(
                          text: context.l10n.startLine,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                      TextSpan(text: part.value),
                    ],
                  )
                  .toList(),
            ),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineMedium
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          AppText(
            context.l10n.turnIdeasIntoDrawnVideo,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 24),
          ProjectStartActions(
            onNew: onNew,
            onOpen: onOpen,
            onVideo: onVideo,
            videoEnabled: videoEnabled,
          ),
        ],
      );
      final board = ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: AppImage.asset(
          HomeLayout.boardAsset,
          fit: BoxFit.contain,
          excludeFromSemantics: true,
        ),
      );
      if (!wide) {
        return Column(
          children: [
            welcome,
            const SizedBox(height: 24),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 580),
              child: board,
            ),
          ],
        );
      }
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Expanded(child: welcome),
            const SizedBox(width: 48),
            Expanded(child: board),
          ],
        ),
      );
    },
  );
}

class ProjectStartActions extends StatelessWidget {
  const ProjectStartActions({
    super.key,
    required this.onNew,
    required this.onOpen,
    this.onVideo,
    this.videoEnabled = true,
  });
  final VoidCallback? onNew, onOpen;
  final VoidCallback? onVideo;
  final bool videoEnabled;
  @override
  Widget build(BuildContext context) => TouchTargetScope(
    child: Wrap(
      alignment: WrapAlignment.center,
      spacing: 16,
      runSpacing: 12,
      children: [
        AppButton.elevatedIcon(
          onPressed: onNew,
          icon: const Icon(Icons.add),
          style: ElevatedButton.styleFrom(minimumSize: const Size(180, 48)),
          label: AppText(context.l10n.newProject),
        ),
        AppButton.secondaryIcon(
          onPressed: onOpen,
          icon: const Icon(Icons.folder_open),
          style: OutlinedButton.styleFrom(minimumSize: const Size(180, 48)),
          label: AppText(context.l10n.openProject),
        ),
        if (onVideo != null)
          AppButton.secondaryIcon(
            onPressed: videoEnabled ? onVideo : null,
            icon: const Icon(Icons.video_library_outlined),
            label: AppText(context.l10n.videoAnnotation),
          ),
      ],
    ),
  );
}

class RecoveryBanner extends StatelessWidget {
  const RecoveryBanner({
    super.key,
    required this.project,
    required this.onRecover,
  });
  final DoodleProject project;
  final VoidCallback? onRecover;
  @override
  Widget build(BuildContext context) => Card(
    elevation: 0,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
    ),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          const Icon(Icons.restore, size: 32),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppText(
                  context.l10n.continueWhereYouLeftOff,
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                AppText(
                  project.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textDirection: TextDirection.ltr,
                ),
                AppText(context.l10n.automaticallySavedOnDevice),
              ],
            ),
          ),
          const SizedBox(width: 12),
          TouchTargetScope(
            child: AppButton.secondary(
              onPressed: onRecover,
              child: AppText(context.l10n.restore),
            ),
          ),
        ],
      ),
    ),
  );
}
