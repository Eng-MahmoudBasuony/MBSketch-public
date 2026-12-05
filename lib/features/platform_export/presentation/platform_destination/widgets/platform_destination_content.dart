import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../../core/document/domain/export_destination.dart';
import '../../../../../core/document/domain/project.dart';
import '../../../domain/export_delivery.dart';
import '../platform_export_cubit.dart';
import '../../../../../l10n/app_strings.dart';
import '../../../../export_session/presentation/export/widgets/export_summary.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/buttons/app_icon_button.dart';
import '../../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import 'destination_card.dart';
import 'composition_row.dart';
import 'export_mode_switch.dart';
import '../../../domain/platform_export_projection.dart';

class PlatformDestinationContent extends StatelessWidget {
  const PlatformDestinationContent({
    super.key,
    required this.projectTitle,
    required this.settings,
    required this.duration,
    required this.state,
    required this.projection,
    required this.onToggle,
    required this.onChoose,
    required this.onPrepare,
  });
  final String projectTitle;
  final ProjectSettings settings;
  final double duration;
  final PlatformExportState state;
  final PlatformExportProjection projection;
  final ValueChanged<String> onToggle;
  final void Function(String sizeKey, String id) onChoose;
  final Future<void> Function(Iterable<OutputBinding>) onPrepare;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return AppDialog.alert(
      title: AppText(context.l10n.exportProject),
      content: SizedBox(
        width: 760,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppText.title(projectTitle),
              ExportSummary(settings: settings, duration: duration),
              const ExportModeSwitch(),
              AppText(context.l10n.whereWillYouPublish),
              AppText(context.l10n.chooseOneMoreDestinations),
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (context, constraints) {
                  final columns = constraints.maxWidth >= 520 ? 2 : 1;
                  final width =
                      (constraints.maxWidth - (columns - 1) * 12) / columns;
                  return Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      for (final d in ExportDestination.all)
                        SizedBox(
                          width: width,
                          child: DestinationCard(
                            destination: d,
                            selected: state.selected.contains(d.id),
                            onTap: () => onToggle(d.id),
                          ),
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 16),
              AppText(
                context
                    .l10n
                    .recommendedDeliverySettingsOriginalProjectStaysUnchanged,
              ),
              for (final choice in projection.compositions) ...[
                const SizedBox(height: 12),
                CompositionRow(
                  choice: choice,
                  onChoose: (id) =>
                      onChoose(choice.binding.destination.sizeKey, id),
                  onPrepare: state.canPrepare && choice.canPrepare
                      ? () => onPrepare([choice.binding])
                      : null,
                ),
              ],
              if (projection.error case final String error
                  when projection.destinations.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: AppText(
                    context.localizeMessage(error),
                    style: TextStyle(color: colors.error),
                  ),
                ),
              if (!projection.supportsMp4)
                AppText(context.l10n.unavailableOnPlatform),
              for (final advice in projection.advice)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: AppText(context.localizeMessage(advice)),
                ),
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: AppText(context.l10n.deliveryDetails),
                children: [
                  for (final details in projection.details)
                    ListTile(
                      title: AppText(
                        context.localizeMessage(details.destination.title),
                      ),
                      trailing: AppIconButton(
                        tooltip: context.l10n.guidelines,
                        onPressed: () => launchUrl(
                          Uri.parse(details.destination.sourceUrl),
                          mode: LaunchMode.externalApplication,
                        ),
                        icon: const Icon(Icons.open_in_new),
                      ),
                      subtitle: AppText(
                        '${details.destination.width} × ${details.destination.height} · ${details.frameRateLabel} fps\n'
                        'MP4 · H.264 · ${details.videoMbps} Mbps\n'
                        'AAC · 48 kHz · 2 ch · ${details.destination.audioKbps} kbps',
                        textDirection: TextDirection.ltr,
                      ),
                    ),
                ],
              ),
              AppText(
                context
                    .l10n
                    .matchingCompositionsPreparedOnceIdenticalDeliverySettingsShareOneFile,
              ),
              const SizedBox(height: 8),
              AppText(context.l10n.filesSavedLocallyNothingUploadedPlatform),
            ],
          ),
        ),
      ),
      actions: [
        AppButton.text(
          onPressed: () => Navigator.pop(context),
          child: AppText(context.l10n.cancel),
        ),
        if (projection.requiresPreparation)
          AppButton.primaryIcon(
            onPressed: state.canPrepare
                ? () => onPrepare(projection.missing)
                : null,
            icon: const Icon(Icons.auto_awesome),
            label: AppText(context.l10n.prepareRequiredCompositions),
          )
        else
          AppButton.primaryIcon(
            onPressed: state.canExport
                ? () => Navigator.pop(context, 'platform')
                : null,
            icon: const Icon(Icons.file_download_outlined),
            label: AppText(
              context.l10n.exportFiles('${projection.deliveries.length}'),
            ),
          ),
      ],
    );
  }
}
