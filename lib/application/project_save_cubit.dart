import 'package:flutter_bloc/flutter_bloc.dart';

import '../domain/project.dart';

class ProjectSaveState {
  const ProjectSaveState({this.path, this.contents, this.saving = false});
  final String? path, contents;
  final bool saving;
  bool get canUpdate => path != null && contents != null;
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

  void attach({String? path, String? contents}) {
    if (isClosed) return;
    _generation++;
    emit(ProjectSaveState(path: path, contents: contents));
  }

  Future<bool> save(DoodleProject project, {bool asCopy = false}) async {
    if (isClosed || state.saving) return false;
    final generation = _generation;
    bool current() => !isClosed && generation == _generation;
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
        if (!current()) return false;
        emit(ProjectSaveState(path: before.path, contents: contents));
        return true;
      }
      final result = await saveNew(project, contents);
      if (!current()) return false;
      if (!result.saved) {
        emit(before);
        return false;
      }
      emit(ProjectSaveState(path: result.path, contents: contents));
      return true;
    } catch (_) {
      if (current()) emit(before);
      rethrow;
    }
  }
}
