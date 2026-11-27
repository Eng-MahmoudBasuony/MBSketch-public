import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/export_destination.dart';
import 'export_delivery.dart';

class PlatformExportState {
  PlatformExportState({
    this.platforms = true,
    this.preparing = false,
    Set<String> selected = const {},
    Map<String, String> preferred = const {},
  }) : selected = Set.unmodifiable(selected),
       preferred = Map.unmodifiable(preferred);
  final bool platforms, preparing;
  final Set<String> selected;
  final Map<String, String> preferred;
}

/// Owns only the export session; committed versions belong to EditorCubit.
class PlatformExportCubit extends Cubit<PlatformExportState> {
  PlatformExportCubit() : super(PlatformExportState());
  void mode(bool platforms) {
    if (state.preparing) return;
    emit(
      PlatformExportState(
        platforms: platforms,
        selected: state.selected,
        preferred: state.preferred,
      ),
    );
  }

  void toggle(String id) {
    if (state.preparing || !ExportDestination.all.any((d) => d.id == id)) {
      return;
    }
    final selected = {...state.selected};
    if (!selected.add(id)) selected.remove(id);
    emit(
      PlatformExportState(
        platforms: state.platforms,
        selected: selected,
        preferred: state.preferred,
      ),
    );
  }

  void choose(String sizeKey, String id) => emit(
    PlatformExportState(
      platforms: state.platforms,
      preparing: state.preparing,
      selected: state.selected,
      preferred: {...state.preferred, sizeKey: id},
    ),
  );
  Future<void> prepare(
    Iterable<OutputBinding> bindings,
    Future<bool> Function(OutputBinding) action,
  ) async {
    if (state.preparing || isClosed) return;
    emit(
      PlatformExportState(
        preparing: true,
        platforms: state.platforms,
        selected: state.selected,
        preferred: state.preferred,
      ),
    );
    try {
      for (final binding in bindings) {
        if (isClosed || !await action(binding)) return;
      }
    } finally {
      if (!isClosed) {
        emit(
          PlatformExportState(
            platforms: state.platforms,
            selected: state.selected,
            preferred: state.preferred,
          ),
        );
      }
    }
  }
}
