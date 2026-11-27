/// Bounded preparation evidence for the director. A timing rejection does not
/// establish that the user supplied ambiguous speech or needs to approve names.
class DirectorSyncFailure extends FormatException {
  DirectorSyncFailure(super.message, Map<String, Object?> diagnostic)
    : diagnostic = Map.unmodifiable(diagnostic);
  final Map<String, Object?> diagnostic;
}
