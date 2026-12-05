import '../../../core/document/domain/export_destination.dart';
import '../../../core/document/domain/output_variant.dart';
import '../../../core/document/domain/project.dart';
import '../../output_variants/domain/output_composition.dart';
import 'export_delivery.dart';

/// Prepared immutable choices for a platform export session. Existing delivery
/// validation and composition rules remain the authority; widgets render this
/// projection without grouping, rebinding or validating the document in build.
class PlatformExportProjection {
  PlatformExportProjection._({
    required this.destinations,
    required this.compositions,
    required this.missing,
    required this.deliveries,
    required this.advice,
    required this.details,
    required this.error,
    required this.supportsMp4,
    required this.requiresPreparation,
  });

  factory PlatformExportProjection.resolve(
    DoodleProject project,
    double duration, {
    required bool supportsMp4,
    required Set<String> selected,
    required Map<String, String> preferred,
  }) {
    final destinations = List<ExportDestination>.unmodifiable(
      ExportDestination.all.where((d) => selected.contains(d.id)),
    );
    final unique = <String, OutputBinding>{};
    for (final destination in destinations) {
      unique.putIfAbsent(
        destination.sizeKey,
        () => bindOutput(
          project,
          destination,
          preferredId: preferred[destination.sizeKey],
        ),
      );
    }
    String? error;
    List<ExportDelivery> deliveries = const [];
    try {
      deliveries = resolveDeliveries(
        project,
        destinations,
        duration,
        preferred: preferred,
      );
    } on OutputValidationFailure catch (failure) {
      error = failure.message;
    }
    final missing = List<OutputBinding>.unmodifiable(
      unique.values.where((binding) => !binding.ready),
    );
    return PlatformExportProjection._(
      destinations: destinations,
      compositions: List.unmodifiable([
        for (final binding in unique.values)
          ExportCompositionChoice(
            binding: binding,
            versions: availableOutputs(project, binding.destination),
            canUseOriginal: canUseOriginal(project, binding.destination),
            canPrepare:
                supportsMp4 &&
                !project.settings.isTransparent &&
                !(binding.destination.maxSeconds != null &&
                    duration > binding.destination.maxSeconds!),
          ),
      ]),
      missing: missing,
      deliveries: List.unmodifiable(deliveries),
      advice: List.unmodifiable(
        destinations.map((d) => d.advice).whereType<String>().toSet(),
      ),
      details: List.unmodifiable([
        for (final destination in destinations)
          ExportDestinationDetails(
            destination,
            destination.rate(project.settings).label,
            destination.encoding(project.settings).videoKbps ~/ 1000,
          ),
      ]),
      error: error,
      supportsMp4: supportsMp4,
      requiresPreparation:
          missing.isNotEmpty &&
          !project.settings.isTransparent &&
          supportsMp4 &&
          error == 'Prepare and approve the required compositions first.',
    );
  }

  final List<ExportDestination> destinations;
  final List<ExportCompositionChoice> compositions;
  final List<OutputBinding> missing;
  final List<ExportDelivery> deliveries;
  final List<String> advice;
  final List<ExportDestinationDetails> details;
  final String? error;
  final bool supportsMp4, requiresPreparation;
  bool get canExport => error == null && supportsMp4;
}

class ExportCompositionChoice {
  ExportCompositionChoice({
    required this.binding,
    required Iterable<OutputVariant> versions,
    required this.canUseOriginal,
    required this.canPrepare,
  }) : versions = List.unmodifiable(versions);
  final OutputBinding binding;
  final List<OutputVariant> versions;
  final bool canUseOriginal, canPrepare;
  bool get hasChoice =>
      versions.length > 1 || (canUseOriginal && versions.isNotEmpty);
}

class ExportDestinationDetails {
  const ExportDestinationDetails(
    this.destination,
    this.frameRateLabel,
    this.videoMbps,
  );
  final ExportDestination destination;
  final String frameRateLabel;
  final int videoMbps;
}
