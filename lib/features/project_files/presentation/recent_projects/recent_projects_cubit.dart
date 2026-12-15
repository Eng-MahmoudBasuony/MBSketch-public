import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/document/domain/project.dart';

class RecentProjectsState {
  const RecentProjectsState({
    this.projects = const [],
    this.paths = const {},
    this.busy = false,
    this.error = '',
  });
  final List<DoodleProject> projects;
  final Map<String, String> paths;
  final bool busy;
  final String error;
}

class RecentProjectsCubit extends Cubit<RecentProjectsState> {
  RecentProjectsCubit({
    required this.read,
    required this.write,
    required this.path,
  }) : super(const RecentProjectsState());
  final Future<List<DoodleProject>> Function() read;
  final Future<void> Function(List<DoodleProject>, {bool reorder}) write;
  final Future<String?> Function(String) path;
  List<DoodleProject>? _undo;

  Future<bool> _run(Future<void> Function() action) async {
    if (state.busy || isClosed) return false;
    final previous = state;
    emit(
      RecentProjectsState(
        projects: previous.projects,
        paths: previous.paths,
        busy: true,
      ),
    );
    try {
      await action();
      return !isClosed;
    } catch (_) {
      if (!isClosed) {
        emit(
          RecentProjectsState(
            projects: previous.projects,
            paths: previous.paths,
            error: 'Could not update recent projects. Please try again.',
          ),
        );
      }
      return false;
    } finally {
      if (!isClosed && state.busy) {
        emit(RecentProjectsState(projects: state.projects, paths: state.paths));
      }
    }
  }

  Future<void> _publish(List<DoodleProject> projects) async {
    final paths = <String, String>{};
    for (final p in projects) {
      // Location metadata is optional; a failed lookup must not roll back a
      // successfully persisted list or prevent cached projects from opening.
      try {
        final value = await path(p.id);
        if (value != null && value.isNotEmpty) paths[p.id] = value;
      } catch (_) {}
    }
    if (!isClosed) {
      emit(
        RecentProjectsState(
          projects: List.unmodifiable(projects),
          paths: Map.unmodifiable(paths),
        ),
      );
    }
  }

  Future<bool> load() => _run(() async {
    await _publish(await read());
  });
  Future<bool> remove(String? id) => _run(() async {
    final before = state.projects;
    final next = id == null
        ? <DoodleProject>[]
        : before.where((p) => p.id != id).toList();
    await write(next);
    _undo = before;
    await _publish(next);
  });
  Future<bool> undo() => _run(() async {
    final before = _undo;
    if (before == null) return;
    final current = await read();
    // Restore removed entries without undoing newer saves or manual ordering.
    final restored = [...current];
    for (var i = before.length - 1; i >= 0; i--) {
      final project = before[i];
      if (restored.any((p) => p.id == project.id)) continue;
      final next = i + 1 < before.length
          ? restored.indexWhere((p) => p.id == before[i + 1].id)
          : -1;
      restored.insert(next < 0 ? restored.length : next, project);
    }
    final bounded = restored.take(8).toList();
    await write(bounded);
    await _publish(bounded);
    _undo = null;
  });

  /// A drag can outlive the order it started with. Resolve both IDs at drop.
  Future<bool> reorderById(String source, String target) async {
    if (isClosed || state.busy || source == target) return false;
    final projects = state.projects;
    final from = projects.indexWhere((p) => p.id == source);
    final to = projects.indexWhere((p) => p.id == target);
    if (from < 0 || to < 0) return false;
    return reorder(from, to);
  }

  /// Indices use Flutter's onReorderItem convention (already adjusted).
  Future<bool> reorder(int from, int to) => _run(() async {
    final next = [...state.projects];
    if (from < 0 ||
        to < 0 ||
        from >= next.length ||
        to >= next.length ||
        from == to) {
      return;
    }
    next.insert(to, next.removeAt(from));
    await write(next, reorder: true);
    await _publish(next);
  });
}
