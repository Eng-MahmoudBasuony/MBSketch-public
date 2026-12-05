import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/document/domain/export_destination.dart';
import '../../../../core/document/domain/project.dart';
import '../../../output_variants/domain/output_composition.dart';
import '../../data/export_delivery.dart';
import 'platform_export_cubit.dart';
import '../../../../l10n/app_strings.dart';
import '../../../export_session/presentation/export/widgets/export_summary.dart';
import '../../../design_system/presentation/buttons/app_button.dart';
import '../../../design_system/presentation/buttons/app_icon_button.dart';
import '../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../design_system/presentation/images/app_image.dart';
import '../../../design_system/presentation/typography/app_text.dart';

class ExportModeSwitch extends StatelessWidget {
  const ExportModeSwitch({super.key});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: SegmentedButton<bool>(
      segments: [
        ButtonSegment(value: true, label: AppText(context.l10n.platforms)),
        ButtonSegment(value: false, label: AppText(context.l10n.editingFiles)),
      ],
      selected: {context.watch<PlatformExportCubit>().state.platforms},
      onSelectionChanged: (v) =>
          context.read<PlatformExportCubit>().mode(v.single),
    ),
  );
}

class PlatformDestinationDialog extends StatelessWidget {
  const PlatformDestinationDialog({
    super.key,
    required this.project,
    required this.duration,
    required this.mp4,
    required this.onPrepare,
  });
  final DoodleProject project;
  final double duration;
  final bool mp4;
  final Future<bool> Function(ExportDestination, OutputBinding) onPrepare;

  @override
  Widget build(BuildContext context) {
    final cubit = context.watch<PlatformExportCubit>();
    final state = cubit.state;
    final selected = ExportDestination.all
        .where((d) => state.selected.contains(d.id))
        .toList();
    final bindings = [
      for (final d in selected)
        bindOutput(project, d, preferredId: state.preferred[d.sizeKey]),
    ];
    final sizes = <String, OutputBinding>{};
    for (final b in bindings) {
      sizes.putIfAbsent(b.destination.sizeKey, () => b);
    }
    String? error;
    List<ExportDelivery> deliveries = const [];
    try {
      deliveries = resolveDeliveries(
        project,
        selected,
        duration,
        preferred: state.preferred,
      );
    } on OutputValidationFailure catch (e) {
      error = e.message;
    }
    final missing = sizes.values.where((b) => !b.ready).toList();
    final colors = Theme.of(context).colorScheme;
    return AppDialog.alert(
      title: AppText(context.l10n.exportProject),
      content: SizedBox(
        width: 760,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppText.title(project.title),
              ExportSummary(settings: project.settings, duration: duration),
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
                          child: _DestinationCard(
                            destination: d,
                            selected: state.selected.contains(d.id),
                            onTap: () => cubit.toggle(d.id),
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
              for (final b in sizes.values) ...[
                const SizedBox(height: 12),
                _CompositionRow(
                  project: project,
                  binding: b,
                  onChoose: (id) => cubit.choose(b.destination.sizeKey, id),
                  onPrepare:
                      state.preparing ||
                          !mp4 ||
                          project.settings.isTransparent ||
                          (b.destination.maxSeconds != null &&
                              duration > b.destination.maxSeconds!)
                      ? null
                      : () => cubit.prepare([
                          b,
                        ], (b) => onPrepare(b.destination, b)),
                ),
              ],
              if (error != null && selected.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: AppText(
                    context.localizeMessage(error),
                    style: TextStyle(color: colors.error),
                  ),
                ),
              if (!mp4) AppText(context.l10n.unavailableOnPlatform),
              for (final advice
                  in selected.map((d) => d.advice).whereType<String>().toSet())
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: AppText(context.localizeMessage(advice)),
                ),
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: AppText(context.l10n.deliveryDetails),
                children: [
                  for (final d in selected)
                    ListTile(
                      title: AppText(context.localizeMessage(d.title)),
                      trailing: AppIconButton(
                        tooltip: context.l10n.guidelines,
                        onPressed: () => launchUrl(
                          Uri.parse(d.sourceUrl),
                          mode: LaunchMode.externalApplication,
                        ),
                        icon: const Icon(Icons.open_in_new),
                      ),
                      subtitle: AppText(
                        '${d.width} × ${d.height} · ${d.rate(project.settings).label} fps\n'
                        'MP4 · H.264 · ${d.encoding(project.settings).videoKbps ~/ 1000} Mbps\n'
                        'AAC · 48 kHz · 2 ch · ${d.audioKbps} kbps',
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
        if (missing.isNotEmpty &&
            !project.settings.isTransparent &&
            mp4 &&
            error == 'Prepare and approve the required compositions first.')
          AppButton.primaryIcon(
            onPressed: state.preparing
                ? null
                : () => cubit.prepare(
                    missing,
                    (b) => onPrepare(b.destination, b),
                  ),
            icon: const Icon(Icons.auto_awesome),
            label: AppText(context.l10n.prepareRequiredCompositions),
          )
        else
          AppButton.primaryIcon(
            onPressed: error == null && mp4 && !state.preparing
                ? () => Navigator.pop(context, 'platform')
                : null,
            icon: const Icon(Icons.file_download_outlined),
            label: AppText(context.l10n.exportFiles('${deliveries.length}')),
          ),
      ],
    );
  }
}

class _DestinationCard extends StatelessWidget {
  const _DestinationCard({
    required this.destination,
    required this.selected,
    required this.onTap,
  });
  final ExportDestination destination;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected
            ? colors.primaryContainer.withValues(alpha: .35)
            : colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: selected ? colors.primary : colors.outlineVariant,
            width: selected ? 2 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                AppImage.svgAsset(
                  'assets/platforms/${destination.brand}.svg',
                  width: 30,
                  height: 30,
                  excludeFromSemantics: true,
                  colorFilter: ColorFilter.mode(
                    colors.onSurface,
                    BlendMode.srcIn,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppText(context.localizeMessage(destination.title)),
                      if (destination.maxSeconds != null)
                        AppText(
                          context.l10n.upMinutes(
                            (destination.maxSeconds! / 60).round(),
                          ),
                        ),
                      AppText.caption(
                        '${destination.width} × ${destination.height}',
                        textDirection: TextDirection.ltr,
                      ),
                    ],
                  ),
                ),
                Icon(
                  selected ? Icons.check_box : Icons.check_box_outline_blank,
                  color: selected ? colors.primary : colors.outline,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CompositionRow extends StatelessWidget {
  const _CompositionRow({
    required this.project,
    required this.binding,
    required this.onChoose,
    required this.onPrepare,
  });
  final DoodleProject project;
  final OutputBinding binding;
  final ValueChanged<String> onChoose;
  final VoidCallback? onPrepare;
  @override
  Widget build(BuildContext context) {
    final d = binding.destination;
    final versions = availableOutputs(project, d);
    final sameAspect = canUseOriginal(project, d);
    final hasChoice =
        versions.length > 1 || (sameAspect && versions.isNotEmpty);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppText(
              '${d.width} × ${d.height}',
              textDirection: TextDirection.ltr,
            ),
            if (!hasChoice && binding.original)
              AppText(context.l10n.originalComposition)
            else if (!hasChoice && binding.variant != null)
              AppText(binding.variant!.name),
            AppText(
              binding.ready ? context.l10n.ready : context.l10n.needsUpdating,
            ),
            if (hasChoice)
              DropdownButton<String>(
                isExpanded: true,
                value: binding.original ? '' : binding.variant?.id,
                items: [
                  if (sameAspect)
                    DropdownMenuItem(
                      value: '',
                      child: AppText(context.l10n.originalComposition),
                    ),
                  for (final v in versions)
                    DropdownMenuItem(
                      value: v.id,
                      child: AppText(v.name, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (id) {
                  if (id != null) onChoose(id);
                },
              ),
            AppButton.textIcon(
              onPressed: onPrepare,
              icon: Icon(
                binding.ready ? Icons.preview_outlined : Icons.auto_awesome,
              ),
              label: AppText(
                binding.ready
                    ? context.l10n.reviewUpdateOutput
                    : context.l10n.prepareApproveComposition,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
