import '../../../core/generation/contracts/studio_generation_stopped.dart';

import 'dart:convert';
import 'dart:io';

import '../domain/director_spend.dart';

// At most 2,200 small reservation rows fit well below this metadata-only limit.
const directorSpendMaxLedgerBytes = 1024 * 1024;

/// In-process queues plus an OS lock serialize independent clients/processes.
/// A separate lock file survives atomic record replacement. Explicitly starting
/// another operation archives the previous journal before replacing its pointer.
class FileDirectorSpendRepository implements DirectorSpendRepository {
  FileDirectorSpendRepository(this.root);
  final Directory root;
  static final Map<String, Future<void>> _queues = {};

  Future<DirectorSpendRecord?> _read(File file, String identity) async {
    if (!await file.exists()) return null;
    if (await file.length() > directorSpendMaxLedgerBytes) {
      throw const StudioGenerationStopped(directorSpendUnavailable);
    }
    try {
      final value = DirectorSpendRecord.fromJson(
        jsonDecode(await file.readAsString()) as Map<String, dynamic>,
      );
      if (value.identity != identity) {
        throw const StudioGenerationStopped(directorSpendUnavailable);
      }
      return value;
    } on TypeError {
      throw const StudioGenerationStopped(directorSpendUnavailable);
    }
  }

  @override
  Future<DirectorSpendRecord?> read(String identity) {
    if (!directorSpendDigest(identity)) {
      throw const StudioGenerationStopped(directorSpendUnavailable);
    }
    return _read(File('${root.path}/$identity.json'), identity);
  }

  @override
  Future<DirectorSpendRecord> transact(
    String identity,
    DirectorSpendRecord Function(DirectorSpendRecord? current) change,
  ) async {
    if (!directorSpendDigest(identity)) {
      throw const StudioGenerationStopped(directorSpendUnavailable);
    }
    await root.create(recursive: true);
    final key = '${await root.resolveSymbolicLinks()}/$identity';
    final previous = _queues[key] ?? Future<void>.value();
    late DirectorSpendRecord result;
    final next = previous.then((_) async {
      final lock = await File('$key.lock').open(mode: FileMode.append);
      final pending = File(
        '$key.$pid.${DateTime.now().microsecondsSinceEpoch}.pending',
      );
      try {
        await lock.lock(FileLock.blockingExclusive);
        final file = File('$key.json');
        final current = await _read(file, identity);
        result = change(current);
        if (result.identity != identity) {
          throw const StudioGenerationStopped(directorSpendUnavailable);
        }
        if (current != null && current.operationId != result.operationId) {
          // Never drop the old charged or uncertain requests when an explicit
          // new operation is requested. Repeated recovery is idempotent.
          final history = Directory('$key.history');
          await history.create(recursive: true);
          final archive = File('${history.path}/${current.operationId}.json');
          final text = jsonEncode(current.toJson());
          if (await archive.exists()) {
            if (await archive.readAsString() != text) {
              throw const StudioGenerationStopped(directorSpendUnavailable);
            }
          } else {
            final temporary = File('${archive.path}.$pid.pending');
            try {
              await temporary.writeAsString(text, flush: true);
              await temporary.rename(archive.path);
            } finally {
              if (await temporary.exists()) await temporary.delete();
            }
          }
        }
        await pending.writeAsString(jsonEncode(result.toJson()), flush: true);
        await pending.rename(file.path);
      } finally {
        if (await pending.exists()) await pending.delete();
        await lock.close();
      }
    });
    final settled = next.catchError((Object _) {});
    _queues[key] = settled;
    try {
      await next;
      return result;
    } finally {
      if (identical(_queues[key], settled)) _queues.remove(key);
    }
  }
}
