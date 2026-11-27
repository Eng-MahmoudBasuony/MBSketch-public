import '../domain/profile_generation_failure.dart';
import '../domain/profile_generation_snapshot.dart';

/// Borrows an exclusive repository lease. Keeps the latest result in memory
/// before persistence, so a disk failure can retry saving without new inference.
class ProfileGenerationJournal {
  ProfileGenerationJournal(this.lease, {this.cached});
  final ProfileGenerationSessionLease? lease;
  final ProfileGenerationSnapshot? cached;
  ProfileGenerationSnapshot? current;
  int _revision = 0;
  Future<ProfileGenerationSnapshot?> load() async {
    final stored = await lease?.read();
    _revision = stored?.revision ?? 0;
    current =
        cached != null &&
            (stored == null ||
                cached!.runId == stored.runId &&
                    cached!.revision > stored.revision)
        ? cached
        : stored;
    _revision = current?.revision ?? 0;
    return current;
  }

  Future<void> save(ProfileGenerationSnapshot next) async {
    current = next.copyWith(revision: _revision + 1);
    try {
      await lease?.write(current!);
      _revision = current!.revision;
    } on ProfileGenerationFailure {
      rethrow;
    } catch (_) {
      throw ProfileGenerationFailure(
        next.stage,
        ProfileFailureKind.storage,
        code: 'checkpoint_write',
      );
    }
  }

  Future<void> record(ProfileGenerationFailure failure) async {
    final s = current;
    if (s != null) await save(s.copyWith(inFlight: false, failure: failure));
  }
}
