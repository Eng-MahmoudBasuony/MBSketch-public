import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/document/domain/export_destination.dart';
import '../../data/export_delivery.dart';

part 'platform_export_state.dart';

/// Owns only the export session; committed versions belong to EditorCubit.
class PlatformExportCubit extends Cubit<PlatformExportState> {
  PlatformExportCubit() : super(PlatformExportState());
  void mode(bool platforms) {
    if (isClosed || state.preparing) return;
    emit(
      PlatformExportState(
        platforms: platforms,
        selected: state.selected,
        preferred: state.preferred,
      ),
    );
  }

  void toggle(String id) {
    if (isClosed ||
        state.preparing ||
        !ExportDestination.all.any((d) => d.id == id)) {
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

  void choose(String sizeKey, String id) {
    if (isClosed) return;
    // Preparation also uses this command to select its newly approved version.
    emit(
      PlatformExportState(
        platforms: state.platforms,
        preparing: state.preparing,
        selected: state.selected,
        preferred: {...state.preferred, sizeKey: id},
      ),
    );
  }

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
