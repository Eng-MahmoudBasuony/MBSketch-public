import 'dart:convert';

import '../../../../core/document/domain/output_variant.dart';
import '../../domain/output_composition.dart';
import '../../../editor/application/editor_cubit.dart';

/// The only approval/removal boundary for derived presentations.
class OutputVersionOperation {
  const OutputVersionOperation(this.editor);
  final EditorCubit editor;
  void approve(OutputVariant variant) {
    if (editor.isClosed) return;
    final source = editor.state.project;
    composeOutput(source, variant);
    final previous = source.outputVariants
        .where((v) => v.id == variant.id)
        .firstOrNull;
    if (previous != null &&
        jsonEncode(previous.toJson()) == jsonEncode(variant.toJson())) {
      return;
    }
    final variants = previous == null
        ? [...source.outputVariants, variant]
        : [
            for (final v in source.outputVariants)
              v.id == variant.id ? variant : v,
          ];
    editor.change(source.copyWith(outputVariants: variants));
  }

  void remove(String id) {
    final source = editor.state.project;
    if (!source.outputVariants.any((v) => v.id == id)) return;
    editor.change(
      source.copyWith(
        outputVariants: source.outputVariants.where((v) => v.id != id).toList(),
      ),
    );
  }
}
