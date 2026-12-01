import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute;

import '../domain/profile_generation_snapshot.dart';
import '../domain/profile_generation_failure.dart';

const profileGenerationManifestByteLimit = 2 * 1024 * 1024;
Map<String, dynamic> _metadata(String path) {
  final file = File(path);
  if (file.lengthSync() > profileGenerationManifestByteLimit) {
    throw const FormatException('Checkpoint manifest too large');
  }
  final value = jsonDecode(file.readAsStringSync());
  if (value is! Map) throw const FormatException('Invalid checkpoint manifest');
  return Map<String, dynamic>.from(value);
}

ProfileGenerationSessionInfo _describeFile(String path) =>
    ProfileGenerationSessionInfo.fromJson(_metadata(path));
ProfileGenerationSnapshot _readSnapshot(String path) {
  final data = _metadata(path), images = <String, Uint8List>{};
  for (final key in ['candidate', 'bestCandidate']) {
    final value = data[key];
    if (value == null) continue;
    if (value is! Map || !profileGenerationHash(value['sha256'])) {
      throw const FormatException('Invalid checkpoint image');
    }
    final digest = value['sha256'] as String;
    final file = File('$path.images/$digest.png');
    if (!file.existsSync() ||
        FileSystemEntity.typeSync(file.path) == FileSystemEntityType.link ||
        file.lengthSync() > profileGenerationImageByteLimit) {
      throw const FormatException('Invalid checkpoint image');
    }
    images[digest] = file.readAsBytesSync();
  }
  return ProfileGenerationSnapshot.fromJson(data, images: images);
}

void _writeSnapshot((String, ProfileGenerationSnapshot) input) {
  final (path, snapshot) = input;
  final folder = Directory('$path.images');
  folder.createSync(recursive: true);
  for (final bytes in [
    snapshot.candidate,
    snapshot.bestCandidate,
  ].whereType<Uint8List>()) {
    final digest = profileGenerationDigest(bytes),
        file = File('${folder.path}/$digest.png');
    if (file.existsSync()) {
      if (FileSystemEntity.typeSync(file.path) == FileSystemEntityType.link ||
          file.lengthSync() > profileGenerationImageByteLimit ||
          profileGenerationDigest(file.readAsBytesSync()) != digest) {
        throw const FormatException('Damaged checkpoint image');
      }
      continue;
    }
    final temp = File('${file.path}.${snapshot.revision}.pending');
    try {
      temp.writeAsBytesSync(bytes, flush: true);
      temp.renameSync(file.path);
    } finally {
      if (temp.existsSync()) temp.deleteSync();
    }
  }
  final text = jsonEncode(snapshot.toJson(inlineImages: false));
  if (utf8.encode(text).length > profileGenerationManifestByteLimit) {
    throw const FormatException('Checkpoint manifest too large');
  }
  final temp = File('$path.pending');
  try {
    temp.writeAsStringSync(text, flush: true);
    temp.renameSync(path);
  } finally {
    if (temp.existsSync()) temp.deleteSync();
  }
}

/// Immutable content-addressed PNGs plus a small atomically replaced manifest.
/// OS locks survive asynchronous work and release after a process crash. The
/// static set additionally prevents two leases in the same Dart process.
class FileProfileGenerationSessions
    implements ProfileGenerationSessionRepository {
  FileProfileGenerationSessions(this.root);
  final Directory root;
  static final _active = <String>{};
  String _path(String scope) =>
      '${root.absolute.path}/${profileGenerationDigest(utf8.encode(scope))}.json';
  @override
  Future<ProfileGenerationSessionInfo?> describe(String scope) async {
    final file = File(_path(scope));
    try {
      if (!await file.exists()) return null;
      return await compute(_describeFile, file.path);
    } on FileSystemException {
      throw ProfileGenerationFailure(
        ProfileGenerationStage.generating,
        ProfileFailureKind.storage,
        code: 'checkpoint_read',
      );
    } catch (_) {
      throw ProfileGenerationFailure(
        ProfileGenerationStage.generating,
        ProfileFailureKind.corruptSession,
        code: 'checkpoint_invalid',
      );
    }
  }

  @override
  Future<ProfileGenerationSessionLease> open(String scope) async {
    final path = _path(scope);
    if (!_active.add(path)) {
      throw ProfileGenerationFailure(
        ProfileGenerationStage.generating,
        ProfileFailureKind.busy,
        code: 'session_locked',
      );
    }
    RandomAccessFile? lock;
    try {
      await root.create(recursive: true);
      lock = await File('$path.lock').open(mode: FileMode.append);
      try {
        await lock.lock(FileLock.exclusive);
      } catch (_) {
        await lock.close();
        lock = null;
        throw ProfileGenerationFailure(
          ProfileGenerationStage.generating,
          ProfileFailureKind.busy,
          code: 'session_locked',
        );
      }
      return _FileGenerationLease(File(path), lock, () => _active.remove(path));
    } catch (error) {
      if (lock != null) await lock.close();
      _active.remove(path);
      if (error is ProfileGenerationFailure) rethrow;
      throw ProfileGenerationFailure(
        ProfileGenerationStage.generating,
        ProfileFailureKind.storage,
        code: 'session_open',
      );
    }
  }
}

class _FileGenerationLease implements ProfileGenerationSessionLease {
  _FileGenerationLease(this.file, this.lock, this.release);
  final File file;
  final RandomAccessFile lock;
  final void Function() release;
  bool _closed = false;
  void _check() {
    if (_closed) throw StateError('Session lease closed');
  }

  @override
  Future<ProfileGenerationSnapshot?> read() async {
    _check();
    try {
      if (!await file.exists()) return null;
      return await compute(_readSnapshot, file.path);
    } on FileSystemException {
      throw ProfileGenerationFailure(
        ProfileGenerationStage.generating,
        ProfileFailureKind.storage,
        code: 'checkpoint_read',
      );
    } catch (_) {
      throw ProfileGenerationFailure(
        ProfileGenerationStage.generating,
        ProfileFailureKind.corruptSession,
        code: 'checkpoint_invalid',
      );
    }
  }

  @override
  Future<void> write(ProfileGenerationSnapshot snapshot) async {
    _check();
    try {
      await compute(_writeSnapshot, (file.path, snapshot));
    } catch (_) {
      throw ProfileGenerationFailure(
        snapshot.stage,
        ProfileFailureKind.storage,
        code: 'checkpoint_write',
      );
    }
  }

  @override
  Future<void> archive() async {
    _check();
    try {
      if (await file.exists()) {
        await file.copy(
          '${file.path}.preserved-${DateTime.now().microsecondsSinceEpoch}',
        );
      }
    } catch (_) {
      throw ProfileGenerationFailure(
        ProfileGenerationStage.generating,
        ProfileFailureKind.storage,
        code: 'checkpoint_archive',
      );
    }
  }

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    try {
      await lock.unlock();
    } finally {
      try {
        await lock.close();
      } finally {
        release();
      }
    }
  }
}
