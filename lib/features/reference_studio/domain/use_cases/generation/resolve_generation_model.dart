import '../../../../../core/generation/contracts/studio_ai.dart';

final class ReferenceModelUnavailable implements Exception {}

/// Read the current picker value for each operation. Resuming a checkpoint
/// can use its saved model without querying the provider again.
Future<String> resolveGenerationModel({
  required StudioAi planner,
  required String selected,
  String fallback = '',
}) async {
  if (selected.trim().isNotEmpty) return selected;
  if (fallback.isNotEmpty) return fallback;
  final connection = await planner.connect();
  final model = connection.model;
  if (!connection.signedIn ||
      model.trim().isEmpty ||
      !connection.models.contains(model)) {
    throw ReferenceModelUnavailable();
  }
  return model;
}
