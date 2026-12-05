import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/document/domain/export_destination.dart';
import '../../../../core/document/domain/project.dart';
import '../../domain/platform_export_projection.dart';
import '../../domain/export_delivery.dart';

part 'platform_export_state.dart';

/// Owns only the export session; committed versions belong to EditorCubit.
class PlatformExportCubit extends Cubit<PlatformExportState> {
  PlatformExportCubit() : super(PlatformExportState());
  Object? _projectionOwner;
  ({DoodleProject project, double duration, bool mp4})? _context;

  /// Presentation supplies its immutable input at mount/update, not in build.
  void configure(
    Object owner,
    DoodleProject project,
    double duration,
    bool supportsMp4,
  ) {
    if (isClosed) return;
    final current = _context;
    if (identical(_projectionOwner, owner) &&
        current != null &&
        identical(current.project, project) &&
        (current.duration == duration ||
            (current.duration.isNaN && duration.isNaN)) &&
        current.mp4 == supportsMp4) {
      return;
    }
    _projectionOwner = owner;
    _context = (project: project, duration: duration, mp4: supportsMp4);
    emit(state.copyWith(projection: _project(state.selected, state.preferred)));
  }

  void releaseProjection(Object owner) {
    if (!identical(owner, _projectionOwner)) return;
    _projectionOwner = null;
    _context = null;
    if (!isClosed) emit(state.copyWith(clearProjection: true));
  }

  PlatformExportProjection? _project(
    Set<String> selected,
    Map<String, String> preferred,
  ) {
    final input = _context;
    if (input == null) return null;
    return PlatformExportProjection.resolve(
      input.project,
      input.duration,
      supportsMp4: input.mp4,
      selected: selected,
      preferred: preferred,
    );
  }

  void mode(bool platforms) {
    if (isClosed || state.preparing) return;
    emit(state.copyWith(platforms: platforms));
  }

  void toggle(String id) {
    if (isClosed ||
        state.preparing ||
        !ExportDestination.all.any((destination) => destination.id == id)) {
      return;
    }
    final selected = {...state.selected};
    if (!selected.add(id)) selected.remove(id);
    emit(
      state.copyWith(
        selected: selected,
        projection: _project(selected, state.preferred),
      ),
    );
  }

  void choose(String sizeKey, String id) {
    if (isClosed) return;
    // Preparation also selects its newly approved version while busy.
    final preferred = {...state.preferred, sizeKey: id};
    emit(
      state.copyWith(
        preferred: preferred,
        projection: _project(state.selected, preferred),
      ),
    );
  }

  Future<void> prepare(
    Iterable<OutputBinding> bindings,
    Future<bool> Function(OutputBinding) action,
  ) async {
    if (state.preparing || isClosed) return;
    emit(state.copyWith(preparing: true));
    try {
      for (final binding in bindings) {
        if (isClosed || !await action(binding)) return;
      }
    } finally {
      if (!isClosed) emit(state.copyWith(preparing: false));
    }
  }
}
