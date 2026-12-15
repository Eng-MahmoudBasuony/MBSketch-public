import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/document/domain/project.dart';

class ProjectSaveState {
  const ProjectSaveState({this.path, this.contents, this.saving = false});
  final String? path, contents;
  final bool saving;
  bool get canUpdate => path != null && contents != null;
}

/// Immutable receipt for the exact session, operation and destination saved.
class ProjectSaveResult {
  const ProjectSaveResult({
    required this.saved,
    required this.path,
    required this.session,
    required this.operation,
  });
  final bool saved;
  final String? path;
  final int session, operation;
}

/// File identity belongs to the editing session, never to portable project JSON.
class ProjectSaveCubit extends Cubit<ProjectSaveState> {
  ProjectSaveCubit({required this.saveNew, required this.update})
    : super(const ProjectSaveState());
  final Future<({bool saved, String? path})> Function(
    DoodleProject,
    String contents,
  )
  saveNew;
  final Future<void> Function(String, String, String) update;

  int _generation = 0;
  int _operation = 0;
  int get session => _generation;
  int get operation => _operation;
  bool isCurrent(ProjectSaveResult result) =>
      !isClosed &&
      result.session == _generation &&
      result.operation == _operation;

  void attach({String? path, String? contents}) {
    if (isClosed) return;
    _generation++;
    emit(ProjectSaveState(path: path, contents: contents));
  }

  Future<bool> save(DoodleProject project, {bool asCopy = false}) async =>
      (await saveWithReceipt(project, asCopy: asCopy)).saved;

  Future<ProjectSaveResult> saveWithReceipt(
    DoodleProject project, {
    bool asCopy = false,
  }) async {
    if (isClosed || state.saving) {
      return ProjectSaveResult(
        saved: false,
        path: null,
        session: _generation,
        operation: _operation,
      );
    }
    final generation = _generation;
    final operation = ++_operation;
    ProjectSaveResult result(bool saved, {String? path}) => ProjectSaveResult(
      saved: saved,
      path: path,
      session: generation,
      operation: operation,
    );
    bool current() =>
        !isClosed && generation == _generation && operation == _operation;
    final before = state;
    final contents = project.encode();
    emit(
      ProjectSaveState(
        path: before.path,
        contents: before.contents,
        saving: true,
      ),
    );
    try {
      if (!asCopy && before.canUpdate) {
        await update(before.path!, before.contents!, contents);
        if (!current()) return result(false);
        emit(ProjectSaveState(path: before.path, contents: contents));
        return result(true, path: before.path);
      }
      final destination = await saveNew(project, contents);
      if (!current()) return result(false);
      if (!destination.saved) {
        emit(before);
        return result(false);
      }
      emit(ProjectSaveState(path: destination.path, contents: contents));
      return result(true, path: destination.path);
    } catch (_) {
      if (current()) emit(before);
      rethrow;
    }
  }
}
