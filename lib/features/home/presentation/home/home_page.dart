import 'package:flutter/material.dart';

import '../../../project_files/application/recent_projects_cubit.dart';
import '../../../../core/document/domain/project.dart';
import '../../../../l10n/app_strings.dart';
import '../../../startup/data/startup_artwork_assets.dart';
import 'widgets/recent_projects.dart';
import 'widgets/home_brand.dart';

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
    StartupArtworkAssets.paperAsset,
    StartupArtworkAssets.logoAsset,
    StartupArtworkAssets.strokeAsset,
    StartupArtworkAssets.pencilAsset,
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
              child: Image.asset(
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
          Text.rich(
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
          LText(
            AppString.turnIdeasIntoDrawnVideo,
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
        child: Image.asset(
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
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.center,
    spacing: 16,
    runSpacing: 12,
    children: [
      ElevatedButton.icon(
        onPressed: onNew,
        icon: const Icon(Icons.add),
        style: ElevatedButton.styleFrom(minimumSize: const Size(180, 48)),
        label: const LText(AppString.newProject),
      ),
      OutlinedButton.icon(
        onPressed: onOpen,
        icon: const Icon(Icons.folder_open),
        style: OutlinedButton.styleFrom(minimumSize: const Size(180, 48)),
        label: const LText(AppString.openProject),
      ),
      if (onVideo != null)
        OutlinedButton.icon(
          onPressed: videoEnabled ? onVideo : null,
          icon: const Icon(Icons.video_library_outlined),
          label: const LText(AppString.videoAnnotation),
        ),
    ],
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
                LText(
                  AppString.continueWhereYouLeftOff,
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                Text(
                  project.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textDirection: TextDirection.ltr,
                ),
                const LText(AppString.automaticallySavedOnDevice),
              ],
            ),
          ),
          const SizedBox(width: 12),
          OutlinedButton(
            onPressed: onRecover,
            child: const LText(AppString.restore),
          ),
        ],
      ),
    ),
  );
}
