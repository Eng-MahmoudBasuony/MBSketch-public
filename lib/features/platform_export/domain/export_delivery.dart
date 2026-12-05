import '../../../core/document/domain/export_destination.dart';
import '../../../core/document/domain/output_variant.dart';
import '../../../core/document/domain/project.dart';
import '../../output_variants/domain/output_composition.dart';

/// Resolves presentation choices without mutating the shared document.
enum OutputBindingStatus { original, ready, stale, missing }

class OutputBinding {
  const OutputBinding._(this.destination, this.variant, this.status);
  final ExportDestination destination;
  final OutputVariant? variant;
  final OutputBindingStatus status;
  bool get original => status == OutputBindingStatus.original;
  bool get ready => original || status == OutputBindingStatus.ready;
}

bool canUseOriginal(DoodleProject source, ExportDestination destination) =>
    (source.settings.size.aspectRatio - destination.width / destination.height)
        .abs() <
    1e-9;

List<OutputVariant> availableOutputs(
  DoodleProject source,
  ExportDestination destination,
) => source.outputVariants
    .where(
      (v) => v.width == destination.width && v.height == destination.height,
    )
    .toList(growable: false);

List<OutputVariant> matchingOutputs(
  DoodleProject source,
  ExportDestination destination,
) => availableOutputs(source, destination)
    .where((v) => v.sourceRevision == outputRevision(source))
    .toList(growable: false);

OutputBinding bindOutput(
  DoodleProject source,
  ExportDestination destination, {
  String? preferredId,
}) {
  final sameAspect = canUseOriginal(source, destination);
  final available = availableOutputs(source, destination);
  OutputBinding candidate(OutputVariant? variant) => OutputBinding._(
    destination,
    variant,
    variant == null
        ? OutputBindingStatus.missing
        : variant.sourceRevision == outputRevision(source)
        ? OutputBindingStatus.ready
        : OutputBindingStatus.stale,
  );
  if (preferredId != null && preferredId.isNotEmpty) {
    // Retain the chosen review candidate even when stale. A deleted choice
    // starts a new version rather than overwriting a different saved version.
    return candidate(available.where((v) => v.id == preferredId).firstOrNull);
  }
  if (sameAspect) {
    return OutputBinding._(destination, null, OutputBindingStatus.original);
  }
  return candidate(
    available
            .where((v) => v.sourceRevision == outputRevision(source))
            .firstOrNull ??
        available.firstOrNull,
  );
}

class ExportDelivery {
  ExportDelivery(List<OutputBinding> bindings)
    : bindings = List.unmodifiable(bindings);
  final List<OutputBinding> bindings;
  ExportDestination get destination => bindings.first.destination;
  DoodleProject project(DoodleProject source) {
    final binding = bindings.first;
    final settings = source.settings.copyWith(
      videoWidth: destination.width,
      videoHeight: destination.height,
      videoRate: destination.rate(source.settings),
      audioSampleRate: 48000,
      audioChannels: 2,
    );
    final variant =
        binding.variant ??
        fitOutput(
          source,
          destination.width,
          destination.height,
          name: destination.title,
        );
    return composeOutput(source, variant).copyWith(
      settings: settings,
      title:
          '${source.title} - ${bindings.map((b) => b.destination.title).join(' + ')}',
    );
  }
}

List<ExportDelivery> resolveDeliveries(
  DoodleProject source,
  Iterable<ExportDestination> selected,
  double duration, {
  Map<String, String> preferred = const {},
}) {
  if (source.settings.isTransparent) {
    throw const OutputValidationFailure(
      'Platform MP4 cannot preserve transparency. Use editing files.',
    );
  }
  final choices = selected.toList(growable: false);
  for (final destination in choices) {
    if (destination.maxSeconds != null && duration > destination.maxSeconds!) {
      throw const OutputValidationFailure(
        'YouTube Shorts must be at most three minutes. Choose YouTube video or shorten a copy of the project.',
      );
    }
  }
  final groups = <String, List<OutputBinding>>{};
  for (final destination in choices) {
    final binding = bindOutput(
      source,
      destination,
      preferredId: preferred[destination.sizeKey],
    );
    if (!binding.ready) {
      throw const OutputValidationFailure(
        'Prepare and approve the required compositions first.',
      );
    }
    final key =
        '${destination.sizeKey}:${destination.rate(source.settings).name}:'
        '${destination.encoding(source.settings).key}:${binding.variant?.id ?? ''}';
    groups.putIfAbsent(key, () => []).add(binding);
  }
  if (groups.isEmpty) {
    throw const OutputValidationFailure('Choose at least one destination.');
  }
  return groups.values.map(ExportDelivery.new).toList(growable: false);
}
