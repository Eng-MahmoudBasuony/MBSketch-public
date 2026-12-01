import '../domain/director_preparation.dart';

import 'dart:convert';

Future<DirectorPreparationRepository>
createDirectorPreparationRepository() async => _MemoryPreparation();

class _MemoryPreparation implements DirectorPreparationRepository {
  final _values = <String, String>{};
  @override
  Future<DirectorPreparation?> read(String projectId) async {
    final value = _values[projectId];
    if (value == null) return null;
    final restored = DirectorPreparation.fromJson(
      jsonDecode(value) as Map<String, dynamic>,
    );
    return restored.projectId == projectId ? restored : null;
  }

  @override
  Future<void> write(
    String projectId,
    DirectorPreparation preparation, {
    required bool Function() active,
  }) async {
    if (!active()) return;
    if (preparation.projectId != projectId) {
      throw const FormatException('Wrong preparation owner');
    }
    final value = jsonEncode(preparation.toJson());
    if (utf8.encode(value).length > directorPreparationMaxBytes) {
      throw const FormatException('Saved preparation is too large');
    }
    if (active()) _values[projectId] = value;
  }
}
