import 'dart:typed_data';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../domain/design_profile.dart';
import '../infrastructure/design_reference_importer.dart';

class DesignProfileDraftState {
  const DesignProfileDraftState(
    this.profile, {
    this.busy = false,
    this.failed = false,
    this.saving = false,
  });
  final DesignProfile profile;
  final bool busy, failed, saving;
}

/// A temporary editor; it borrows a catalog save callback and owns no project
/// or document history. Failed persistence keeps the editable draft open.
/// Pending decoding is superseded when the dialog closes.
class DesignProfileDraftCubit extends Cubit<DesignProfileDraftState> {
  DesignProfileDraftCubit(
    DesignProfile profile, {
    this.importer = const DesignReferenceImporter(),
  }) : super(DesignProfileDraftState(profile));
  final DesignReferenceImporter importer;
  int _epoch = 0;
  bool update({String? name, String? direction, String? style}) {
    if (state.busy || isClosed) return false;
    try {
      emit(
        DesignProfileDraftState(
          state.profile.copyWith(
            name: name,
            direction: direction,
            design: style == null
                ? null
                : state.profile.design.copyWith(style: style),
          ),
        ),
      );
      return true;
    } catch (_) {
      emit(DesignProfileDraftState(state.profile, failed: true));
      return false;
    }
  }

  Future<void> add(String name, Uint8List bytes) async {
    if (state.busy || isClosed) return;
    final epoch = ++_epoch;
    final before = state.profile;
    emit(DesignProfileDraftState(before, busy: true));
    try {
      if (before.references.length >= designReferenceLimit) {
        throw const FormatException('Too many references');
      }
      final reference = await importer.import(name, bytes);
      if (isClosed || epoch != _epoch) return;
      emit(
        DesignProfileDraftState(
          before.copyWith(references: [...before.references, reference]),
        ),
      );
    } catch (_) {
      if (!isClosed && epoch == _epoch) {
        emit(DesignProfileDraftState(before, failed: true));
      }
    }
  }

  void remove(int index) {
    if (state.busy ||
        isClosed ||
        index < 0 ||
        index >= state.profile.references.length) {
      return;
    }
    emit(
      DesignProfileDraftState(
        state.profile.copyWith(
          references: [
            for (final entry in state.profile.references.indexed)
              if (entry.$1 != index) entry.$2,
          ],
        ),
      ),
    );
  }

  void move(int index, int delta) {
    final refs = [...state.profile.references];
    if (state.busy ||
        isClosed ||
        index < 0 ||
        index >= refs.length ||
        index + delta < 0 ||
        index + delta >= refs.length) {
      return;
    }
    final ref = refs.removeAt(index);
    refs.insert(index + delta, ref);
    emit(DesignProfileDraftState(state.profile.copyWith(references: refs)));
  }

  void note(int index, String note) {
    if (state.busy ||
        isClosed ||
        index < 0 ||
        index >= state.profile.references.length) {
      return;
    }
    try {
      final refs = [...state.profile.references];
      final ref = refs[index];
      refs[index] = ref.withNote(note);
      emit(DesignProfileDraftState(state.profile.copyWith(references: refs)));
    } catch (_) {
      emit(DesignProfileDraftState(state.profile, failed: true));
    }
  }

  Future<bool> submit(Future<bool> Function(DesignProfile) persist) async {
    if (state.busy || isClosed) return false;
    final snapshot = state.profile;
    final epoch = ++_epoch;
    emit(DesignProfileDraftState(snapshot, busy: true, saving: true));
    var saved = false;
    try {
      saved = await persist(snapshot);
    } catch (_) {
      /* Keep the editable draft. */
    }
    if (isClosed || epoch != _epoch) return false;
    emit(DesignProfileDraftState(snapshot, failed: !saved));
    return saved;
  }

  @override
  Future<void> close() {
    _epoch++;
    return super.close();
  }
}
