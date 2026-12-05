import 'package:flutter/material.dart';

import '../../../../l10n/app_strings.dart';
import '../../data/app_info_repository.dart';
import '../../domain/app_version.dart';
import '../../domain/release_entry.dart';
import '../../../design_system/presentation/branding/brand_logo.dart';
import '../../../design_system/presentation/typography/app_text.dart';

export '../../domain/app_version.dart';
export '../../domain/release_entry.dart';

/// Package metadata identifies this build; bundled assets supply release notes.
class AppInfoPage extends StatelessWidget {
  const AppInfoPage({
    super.key,
    required this.releases,
    required this.installedVersion,
    required this.history,
  });
  final List<ReleaseEntry> releases;
  final bool history;
  final AppVersion? installedVersion;

  static Future<void> open(BuildContext context, {bool history = false}) async {
    final repository = AppInfoRepository();
    final versionFuture = repository.readInstalledVersion();
    final entries = await repository.readReleaseHistory();
    final installed = await versionFuture;
    if (!context.mounted) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => AppInfoPage(
          releases: entries,
          installedVersion: installed,
          history: history,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ar = Localizations.localeOf(context).languageCode == 'ar';
    final colors = Theme.of(context).colorScheme;
    final current = installedVersion == null
        ? null
        : releases
              .where((entry) => entry.matches(installedVersion!))
              .firstOrNull;
    final archive = releases.where((entry) => !identical(entry, current));
    return Scaffold(
      appBar: AppBar(
        title: AppText(
          history ? context.l10n.whatSNew : context.l10n.aboutMbsketch,
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 860),
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: colors.primaryContainer.withValues(alpha: .35),
                  border: Border.all(color: colors.outlineVariant),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const BrandLogo(size: 72, showName: false),
                    const SizedBox(height: 16),
                    const BrandWordmark(fontSize: 34),
                    const SizedBox(height: 8),
                    AppText(context.l10n.bringIdeasLifeOneStrokeAtTime),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (installedVersion == null)
                          AppText(context.l10n.versionInformationUnavailable),
                        if (installedVersion != null)
                          Chip(
                            avatar: const Icon(
                              Icons.verified_outlined,
                              size: 18,
                            ),
                            label: AppText(
                              '${context.l10n.version} ${installedVersion!.version}',
                            ),
                          ),
                        if (installedVersion != null &&
                            installedVersion!.buildNumber.isNotEmpty)
                          Chip(
                            label: AppText(
                              '${context.l10n.build} ${installedVersion!.buildNumber}',
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              if (!history) ...[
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
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.history),
                  title: AppText(context.l10n.whatSNew),
                  subtitle: AppText(
                    context.l10n.exploreReleaseCompleteRecordedHistory,
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push<void>(
                    MaterialPageRoute(
                      builder: (_) => AppInfoPage(
                        releases: releases,
                        installedVersion: installedVersion,
                        history: true,
                      ),
                    ),
                  ),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.description_outlined),
                  title: AppText(context.l10n.openSourceLicenses),
                  onTap: () => showLicensePage(
                    context: context,
                    applicationName: 'MBSketch',
                    applicationVersion: installedVersion?.fullVersion,
                    applicationLegalese: context
                        .l10n
                        .mbsketchLicensedUnderAgpl30SomeBundledAssetsAlsoAppearOpen,
                  ),
                ),
                const SizedBox(height: 16),
                AppText.caption(
                  context
                      .l10n
                      .builtFlutterSourceNoticesAvailableOpenSourceLicenses,
                ),
              ] else ...[
                AppText(
                  context.l10n.currentRelease,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                if (current != null)
                  _ReleaseCard(entry: current, current: true, ar: ar)
                else
                  AppText(context.l10n.releaseNotesInstalledBuildUnavailable),
                const SizedBox(height: 24),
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
                if (releases.isEmpty)
                  AppText(context.l10n.releaseHistoryUnavailable),
                for (final entry in archive)
                  _ReleaseCard(entry: entry, current: false, ar: ar),
              ],
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReleaseCard extends StatelessWidget {
  const _ReleaseCard({
    required this.entry,
    required this.current,
    required this.ar,
  });
  final ReleaseEntry entry;
  final bool current, ar;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: current ? colors.primary : colors.outlineVariant,
        ),
      ),
      child: ExpansionTile(
        key: PageStorageKey(entry.version),
        initiallyExpanded: current,
        leading: Icon(
          current ? Icons.auto_awesome_outlined : Icons.history,
          color: colors.primary,
        ),
        title: AppText(
          '${context.l10n.version} ${entry.version}',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: AppText(
          current ? context.l10n.installedRelease : context.l10n.viewChanges,
        ),
        childrenPadding: const EdgeInsetsDirectional.fromSTEB(20, 0, 20, 16),
        children: [
          for (final change in ar ? entry.arabic : entry.english)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 10, top: 3),
                    child: Icon(
                      Icons.check_circle_outline,
                      size: 17,
                      color: colors.primary,
                    ),
                  ),
                  Expanded(
                    child: AppText(change, style: const TextStyle(height: 1.5)),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
