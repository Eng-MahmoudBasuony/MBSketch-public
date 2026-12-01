/// A client-side spending/operation barrier, not invalid model output. Callers
/// must propagate it rather than spend another request repairing a response.
class StudioGenerationStopped extends FormatException {
  const StudioGenerationStopped(super.message);
}
